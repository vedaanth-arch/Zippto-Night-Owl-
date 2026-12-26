-- Zippto Night Owl | M4 | DuckDB | one read-only query, one result table
-- Run from the folder containing orders.csv, experiment_assignment.csv and cost_rider_by_hour.csv.
-- Cost sheet rows appear in the audit as evidence; compare night rates before using CM.
-- All assigned customers remain in the denominator, even if they never ordered.
-- Commission (22%), packaging (Rs 7), rider (Rs 58) are the PRELIMINARY M2 night
-- parameters; change them in params only after checking the original cost sheet.
-- Shared store-night costs are not marginal to randomized user assignment.
-- Financial metrics: variable CM before refunds AND an explicitly marked
-- refund-timestamp proxy. Exact refund-linked CM requires validated original
-- order linkage; do not treat the proxy as that final answer.
WITH
params AS (
    SELECT TIMESTAMP '2026-09-28 00:00:00' AS launch,
           TIMESTAMP '2026-11-24 00:00:00' AS cutoff,
           0.22::DOUBLE AS goods_rate, 7.0::DOUBLE AS packaging,
           58.0::DOUBLE AS night_rider
),
-- M1: normalize and deduplicate the raw order file.
raw_orders AS (
    SELECT * FROM read_csv_auto('orders.csv', all_varchar=true)
),
exact_dedup AS (SELECT DISTINCT * FROM raw_orders),
business_records AS (
    SELECT DISTINCT order_id, customer_id, store_id, rider_id,
        CASE
            WHEN lower(trim(city)) IN ('bengaluru','bangalore','blr') THEN 'Bengaluru'
            WHEN lower(trim(city)) IN ('mumbai','bombay','bom') THEN 'Mumbai'
            WHEN lower(trim(city)) IN ('gurugram','gurgaon','ggn') THEN 'Gurugram'
            WHEN lower(trim(city)) IN ('hyderabad','hyd') THEN 'Hyderabad'
        END AS city,
        CASE WHEN regexp_matches(trim(created_at),'(Z|[+-][0-9]{2}:?[0-9]{2})$')
             THEN try_cast(created_at AS TIMESTAMPTZ) AT TIME ZONE 'Asia/Kolkata'
             ELSE try_cast(created_at AS TIMESTAMP) END AS created_at_ist,
        upper(trim(status)) AS status,
        try_cast(gmv AS DECIMAL(18,2)) AS gmv,
        try_cast(discount AS DECIMAL(18,2)) AS discount,
        try_cast(delivery_fee AS DECIMAL(18,2)) AS delivery_fee,
        promo_code, try_cast(promised_minutes AS DOUBLE) AS promised_minutes,
        try_cast(delivered_minutes AS DOUBLE) AS delivered_minutes
    FROM exact_dedup
    WHERE try_cast(is_test AS BOOLEAN)=FALSE
),
conflicts AS (
    SELECT order_id FROM business_records GROUP BY order_id HAVING count(*)>1
),
canonical AS (
    SELECT b.* FROM business_records b
    WHERE NOT EXISTS (SELECT 1 FROM conflicts c WHERE b.order_id=c.order_id)
),
-- Detect common assignment headers, preserving raw labels for the audit.
-- If neither label maps to control/free_delivery, use the audit to identify
-- the actual column and labels. Do NOT guess what arbitrary A/B labels mean.
assignment_json AS (
    SELECT to_json(a) AS j
    FROM read_csv_auto('experiment_assignment.csv', all_varchar=true) a
),
assignment_raw AS (
    SELECT nullif(trim(coalesce(
        json_extract_string(j,'$.customer_id'),json_extract_string(j,'$.user_id')
    )), '') AS customer_id,
    nullif(trim(coalesce(
        json_extract_string(j,'$.experiment_group'),json_extract_string(j,'$.group'),
        json_extract_string(j,'$.group_name'),json_extract_string(j,'$.variant'),
        json_extract_string(j,'$.assignment'),json_extract_string(j,'$.treatment_group'),
        json_extract_string(j,'$.experiment_arm'),json_extract_string(j,'$.arm'),
        json_extract_string(j,'$.assigned_group'),json_extract_string(j,'$.experiment_variant'),
        json_extract_string(j,'$.variant_name'),json_extract_string(j,'$.bucket')
    )), '') AS raw_label
    FROM assignment_json
),
assignment_labels AS (
    SELECT *, regexp_replace(lower(raw_label),'[^a-z0-9]+','_','g') AS normalized_label
    FROM assignment_raw
),
assignment_norm AS (
    SELECT customer_id, raw_label,
        CASE WHEN normalized_label IN ('control','control_group','paid_delivery','standard_delivery')
                 THEN 'control'
             WHEN normalized_label IN ('free_delivery','free_delivery_group','free','treatment','treatment_group')
                 THEN 'free_delivery' END AS experiment_group
    FROM assignment_labels
),
assignment_ids AS (
    SELECT customer_id, count(*) AS rows_per_id,
           count(DISTINCT experiment_group) AS distinct_groups,
           count(*) FILTER (WHERE experiment_group IS NULL) AS invalid_rows,
           min(experiment_group) AS experiment_group
    FROM assignment_norm WHERE customer_id IS NOT NULL GROUP BY customer_id
),
assignments AS (
    SELECT customer_id, experiment_group FROM assignment_ids
    WHERE distinct_groups=1 AND invalid_rows=0
),
group_counts AS (
    SELECT count(*) FILTER (WHERE experiment_group='control') AS nc,
           count(*) FILTER (WHERE experiment_group='free_delivery') AS nt
    FROM assignments
),
-- Record full post-launch period and isolated week-9 partial boundary.
-- Weeks 1-8 are 28 Sep through 22 Nov; 23 Nov is not a full week.
periods AS (
    SELECT 'pre_launch' AS period, 0 AS week_no, launch-INTERVAL '56 days' AS start_at, launch AS end_at FROM params
    UNION ALL
    SELECT 'post_launch', 0, launch, cutoff FROM params
    UNION ALL
    SELECT 'week_' || lpad(w::VARCHAR,2,'0'), w::INTEGER,
           launch+(w-1)*INTERVAL '7 days',
           least(launch+w*INTERVAL '7 days',cutoff)
    FROM params CROSS JOIN range(1,10) AS x(w)
    WHERE launch+(w-1)*INTERVAL '7 days' < cutoff
),
eligible_orders AS (
    SELECT o.*, a.experiment_group,
           extract(hour FROM o.created_at_ist)<4 AS is_night,
           (p.goods_rate*(o.gmv-o.discount)+o.delivery_fee
            -p.packaging-p.night_rider)::DOUBLE AS variable_cm
    FROM canonical o JOIN assignments a USING(customer_id)
    CROSS JOIN params p
    WHERE o.created_at_ist>=p.launch-INTERVAL '56 days'
      AND o.created_at_ist<p.cutoff
      AND o.status IN ('DELIVERED','REFUNDED')
),
-- Night-order delivered GMV and additive variable contribution;
-- refund proxy: signed refund rows grouped by their OWN timestamp and customer.
-- Do not count refunds as orders, and never subtract a negative refund twice.
user_activity AS (
    SELECT o.customer_id, t.period,
        count(*) FILTER (WHERE status='DELIVERED') AS all_orders,
        count(*) FILTER (WHERE status='DELIVERED' AND is_night) AS night_orders,
        count(*) FILTER (WHERE status='DELIVERED' AND NOT is_night) AS day_orders,
        coalesce(sum(gmv) FILTER (WHERE status='DELIVERED'),0)::DOUBLE AS all_gmv,
        coalesce(sum(gmv) FILTER (WHERE status='DELIVERED' AND is_night),0)::DOUBLE AS night_gmv,
        coalesce(sum(delivery_fee) FILTER (WHERE status='DELIVERED' AND is_night),0)::DOUBLE AS night_fees,
        coalesce(sum(variable_cm) FILTER (WHERE status='DELIVERED' AND is_night),0)::DOUBLE AS cm_before_refunds,
        coalesce(sum(gmv) FILTER (WHERE status='REFUNDED' AND is_night),0)::DOUBLE AS signed_night_refund_proxy,
        count(*) FILTER (WHERE status='DELIVERED' AND is_night AND delivery_fee=0) AS waived_fee_orders
    FROM eligible_orders o JOIN periods t
      ON o.created_at_ist>=t.start_at AND o.created_at_ist<t.end_at
    GROUP BY o.customer_id,t.period
),
user_period AS (
    SELECT a.customer_id,a.experiment_group,t.period,t.week_no,
        coalesce(u.all_orders,0) AS all_orders,
        coalesce(u.night_orders,0) AS night_orders,
        coalesce(u.day_orders,0) AS day_orders,
        coalesce(u.all_gmv,0) AS all_gmv,
        coalesce(u.night_gmv,0) AS night_gmv,
        coalesce(u.night_fees,0) AS night_fees,
        coalesce(u.cm_before_refunds,0) AS cm_before_refunds,
        coalesce(u.signed_night_refund_proxy,0) AS signed_night_refund_proxy,
        coalesce(u.cm_before_refunds,0)+p.goods_rate*coalesce(u.signed_night_refund_proxy,0) AS cm_refund_timestamp_proxy,
        coalesce(u.waived_fee_orders,0) AS waived_fee_orders
    FROM assignments a CROSS JOIN periods t CROSS JOIN params p
    LEFT JOIN user_activity u ON a.customer_id=u.customer_id AND t.period=u.period
),
-- Compare the same user's early and late weekly activity, not independent weeks.
novelty_user AS (
    SELECT customer_id,experiment_group,
        (sum(night_orders) FILTER (WHERE week_no IN (7,8))
         -sum(night_orders) FILTER (WHERE week_no IN (1,2)))/2.0 AS late_minus_early
    FROM user_period
    WHERE week_no IN (1,2,7,8)
    GROUP BY customer_id,experiment_group
),
-- Baseline geographic check: pre-launch dominant purchase city, plus non-buyers.
pre_city_counts AS (
    SELECT o.customer_id,o.city,count(*) AS order_count
    FROM eligible_orders o CROSS JOIN params p
    WHERE o.status='DELIVERED' AND o.created_at_ist<p.launch AND o.city IS NOT NULL
    GROUP BY o.customer_id,o.city
),
pre_dominant_city AS (
    SELECT customer_id,city FROM pre_city_counts
    QUALIFY row_number() OVER(PARTITION BY customer_id ORDER BY order_count DESC,city)=1
),
city_categories AS (
    SELECT unnest(['Bengaluru','Gurugram','Hyderabad','Mumbai','No pre-launch city']) AS city
),
-- Numerator X and denominator Y, one observation per randomized user.
-- Y=1: mean/user; Y=orders: ratio of group totals (AOV and margin/order).
-- Percentages are scaled by 100, so differences are percentage points.
metric_points AS (
    SELECT '02 Baseline balance' AS section, u.period,u.customer_id,u.experiment_group,
           m.metric,m.x::DOUBLE AS x,m.y::DOUBLE AS y
    FROM user_period u
    CROSS JOIN LATERAL (VALUES
        ('Delivered orders / assigned user',u.all_orders,1),
        ('GMV / assigned user (INR)',u.all_gmv,1),
        ('Any delivered order (%)',100.0*(u.all_orders>0)::INTEGER,1)
    ) m(metric,x,y) WHERE u.period='pre_launch'
    UNION ALL
    SELECT '02 Baseline balance','pre_launch',a.customer_id,a.experiment_group,
           'Dominant city: '||c.city||' (%)',
           100.0*(coalesce(d.city,'No pre-launch city')=c.city)::INTEGER,1.0
    FROM assignments a CROSS JOIN city_categories c
    LEFT JOIN pre_dominant_city d ON a.customer_id=d.customer_id
    UNION ALL
    SELECT CASE WHEN u.week_no=0 THEN '03 Experiment effects' ELSE '04 Weekly novelty' END,
           u.period,u.customer_id,u.experiment_group,m.metric,m.x::DOUBLE,m.y::DOUBLE
    FROM user_period u
    CROSS JOIN LATERAL (VALUES
        ('Night conversion (%)',100.0*(u.night_orders>=1)::INTEGER,1),
        ('Night orders / assigned user',u.night_orders,1),
        ('Night repeat per assigned user (%)',100.0*(u.night_orders>=2)::INTEGER,1),
        ('Night repeat among night buyers (%)',100.0*(u.night_orders>=2)::INTEGER,(u.night_orders>=1)::INTEGER),
        ('Night AOV (INR)',u.night_gmv,u.night_orders),
        ('Night GMV / assigned user (INR)',u.night_gmv,1),
        ('Day orders / assigned user',u.day_orders,1),
        ('Night delivery fees / order (INR)',u.night_fees,u.night_orders),
        ('Night zero-fee orders (%)',100.0*u.waived_fee_orders,u.night_orders),
        ('Variable CM before refunds / assigned user (INR)',u.cm_before_refunds,1),
        ('Variable CM before refunds / order (INR)',u.cm_before_refunds,u.night_orders),
        ('Variable CM refund-timestamp PROXY / assigned user (INR)',u.cm_refund_timestamp_proxy,1),
        ('Variable CM refund-timestamp PROXY / order (INR)',u.cm_refund_timestamp_proxy,u.night_orders),
        ('Signed night refund-timestamp proxy / assigned user (INR)',u.signed_night_refund_proxy,1)
    ) m(metric,x,y)
    WHERE u.period<>'pre_launch' AND
       (u.week_no=0 OR m.metric IN ('Night conversion (%)','Night orders / assigned user',
            'Night AOV (INR)','Variable CM before refunds / assigned user (INR)'))
    UNION ALL
    SELECT '05 Novelty significance','weeks_07_08_vs_01_02',customer_id,experiment_group,
           'Late minus early night orders/user/week',late_minus_early,1.0
    FROM novelty_user
),
-- Clustered delta-method SE at the customer level for every ratio/mean.
-- Var(X-rY)/(n*mean(Y)^2), where r=sum(X)/sum(Y).
group_stats AS (
    SELECT section,period,metric,experiment_group,count(*) AS n,
           sum(x) AS numerator,sum(y) AS denominator,
           sum(x)/nullif(sum(y),0) AS estimate,avg(y) AS mean_y,
           var_samp(x) AS var_x,var_samp(y) AS var_y,covar_samp(x,y) AS cov_xy
    FROM metric_points GROUP BY section,period,metric,experiment_group
),
group_se AS (
    SELECT *,
        CASE WHEN n>1 AND mean_y>0 AND var_x IS NOT NULL
                  AND var_y IS NOT NULL AND cov_xy IS NOT NULL THEN
          greatest(0.0,var_x+estimate*estimate*var_y-2.0*estimate*cov_xy)
          /nullif(n*mean_y*mean_y,0) END AS var_estimate
    FROM group_stats
),
effects AS (
    SELECT c.section,c.period,c.metric,c.estimate AS control,t.estimate AS free_delivery,
        t.estimate-c.estimate AS difference,
        CASE WHEN c.estimate>0 AND c.section<>'05 Novelty significance' THEN 100.0*(t.estimate/c.estimate-1) END AS relative_lift_pct,
        sqrt(c.var_estimate+t.var_estimate) AS se,
        c.n AS n_control,t.n AS n_free_delivery,
        c.numerator AS control_numerator,c.denominator AS control_denominator,
        t.numerator AS free_numerator,t.denominator AS free_denominator
    FROM group_se c JOIN group_se t USING(section,period,metric)
    WHERE c.experiment_group='control' AND t.experiment_group='free_delivery'
),
z_stats AS (
    SELECT *, CASE WHEN se>0 THEN abs(difference/se)
                   WHEN se=0 AND difference=0 THEN 0.0 END AS abs_z
    FROM effects
),
-- Stable two-sided normal approximation (A&S tail polynomial).
-- Large-sample, unadjusted 95% CI; no order-row pseudo-replication.
tail_terms AS (
    SELECT *,1.0/(1.0+0.2316419*abs_z) AS k FROM z_stats
),
effect_results AS (
    SELECT section,period,metric,control,free_delivery,difference,relative_lift_pct,
           difference-1.95996398454*se AS ci95_low,
           difference+1.95996398454*se AS ci95_high,
           CASE WHEN abs_z IS NOT NULL THEN least(1.0,greatest(0.0,
             2.0*exp(-0.5*abs_z*abs_z)/sqrt(2.0*pi())*
             (0.319381530*k-0.356563782*k*k+1.781477937*pow(k,3)
             -1.821255978*pow(k,4)+1.330274429*pow(k,5)))) END AS p_value,
           n_control,n_free_delivery,
           'control numerator/denominator='||round(control_numerator,6)::VARCHAR||'/'||round(control_denominator,6)::VARCHAR||
           '; treatment numerator/denominator='||round(free_numerator,6)::VARCHAR||'/'||round(free_denominator,6)::VARCHAR AS detail
    FROM tail_terms
),
-- Expected randomization is 50:50: Pearson chi-square with 1 df.
allocation_test AS (
    SELECT nc,nt,pow(nt-nc,2)/nullif((nt+nc)::DOUBLE,0) AS chi2,
        abs(nt-nc)/sqrt(nullif((nt+nc)::DOUBLE,0)) AS z
    FROM group_counts
),
-- Audit output kept in the same result table. All exceptions must be investigated.
audit AS (
    SELECT 'Raw assignment rows' AS metric,count(*)::VARCHAR AS detail FROM assignment_raw
    UNION ALL SELECT 'Assignment CSV column names',coalesce((SELECT json_keys(j)::VARCHAR FROM assignment_json LIMIT 1),'EMPTY')
    UNION ALL SELECT 'Missing assignment ID',count(*)::VARCHAR FROM assignment_norm WHERE customer_id IS NULL
    UNION ALL SELECT 'Unknown or missing group label',count(*)::VARCHAR FROM assignment_norm WHERE experiment_group IS NULL
    UNION ALL SELECT 'Assignment excess rows',coalesce(sum(rows_per_id-1),0)::VARCHAR FROM assignment_ids
    UNION ALL SELECT 'Conflicting assignment IDs',count(*)::VARCHAR FROM assignment_ids WHERE distinct_groups>1
    UNION ALL SELECT 'Invalid assignment IDs excluded',count(*)::VARCHAR FROM assignment_ids WHERE distinct_groups<>1 OR invalid_rows>0
    UNION ALL SELECT 'Raw assignment label: '||coalesce(raw_label,'NULL'),count(*)::VARCHAR FROM assignment_norm GROUP BY raw_label
    UNION ALL SELECT 'Canonical rows',count(*)::VARCHAR FROM canonical
    UNION ALL SELECT 'Unresolved business-conflict IDs',count(*)::VARCHAR FROM conflicts
    UNION ALL SELECT 'Canonical missing timestamp',count(*)::VARCHAR FROM canonical WHERE created_at_ist IS NULL
    UNION ALL SELECT 'Canonical delivered invalid finances',count(*)::VARCHAR FROM canonical WHERE status='DELIVERED' AND (gmv IS NULL OR gmv<=0 OR discount IS NULL OR delivery_fee IS NULL)
    UNION ALL SELECT 'Post-launch delivered night orders (all customers)',count(*)::VARCHAR FROM canonical CROSS JOIN params WHERE status='DELIVERED' AND created_at_ist>=launch AND created_at_ist<cutoff AND extract(hour FROM created_at_ist)<4
    UNION ALL SELECT 'Post-launch delivered night orders without valid assignment',count(*)::VARCHAR FROM canonical o CROSS JOIN params p LEFT JOIN assignments a ON o.customer_id=a.customer_id WHERE o.status='DELIVERED' AND o.created_at_ist>=p.launch AND o.created_at_ist<p.cutoff AND extract(hour FROM o.created_at_ist)<4 AND a.customer_id IS NULL
    UNION ALL SELECT 'Week 09 boundary rows (delivered night)',count(*)::VARCHAR FROM canonical WHERE status='DELIVERED' AND created_at_ist>=TIMESTAMP '2026-11-23' AND created_at_ist<TIMESTAMP '2026-11-24' AND extract(hour FROM created_at_ist)<4
    UNION ALL SELECT 'Last observed IST timestamp',max(created_at_ist)::VARCHAR FROM canonical
    UNION ALL SELECT 'Cost sheet source row',to_json(c)::VARCHAR FROM read_csv_auto('cost_rider_by_hour.csv',all_varchar=true) c
    UNION ALL SELECT 'Finance model', 'PRELIMINARY: 22% of GMV after discount + fee - Rs 7 packaging - Rs 58 night rider; shared fixed costs excluded'
    UNION ALL SELECT 'Refund model','PROXY ONLY: customer + refund-row IST timestamp; original order link and fee/discount reversals not verified'
),
audit_rows AS (
    SELECT '01 Data/randomization checks' AS section,'all' AS period,metric,
           NULL::DOUBLE AS control,NULL::DOUBLE AS free_delivery,NULL::DOUBLE AS difference,
           NULL::DOUBLE AS relative_lift_pct,NULL::DOUBLE AS ci95_low,NULL::DOUBLE AS ci95_high,
           NULL::DOUBLE AS p_value,NULL::BIGINT AS n_control,NULL::BIGINT AS n_free_delivery,detail
    FROM audit
    UNION ALL
    SELECT '01 Data/randomization checks','all','50:50 SRM (assigned user counts)',
           nc::DOUBLE,nt::DOUBLE,(nt-nc)::DOUBLE,NULL,NULL,NULL,
           CASE WHEN z IS NOT NULL THEN least(1.0,greatest(0.0,
             2.0*exp(-0.5*z*z)/sqrt(2.0*pi())*
             (0.319381530*k-0.356563782*k*k+1.781477937*pow(k,3)
             -1.821255978*pow(k,4)+1.330274429*pow(k,5)))) END,
           nc,nt,'Chi-square (1 df)='||coalesce(round(chi2,6)::VARCHAR,'NULL')||
           '; expect p >= .05 (does not prove randomization)'
    FROM (SELECT *,1.0/(1.0+0.2316419*z) AS k FROM allocation_test) s
),
all_results AS (
    SELECT * FROM audit_rows UNION ALL SELECT * FROM effect_results
)
SELECT section,period,metric,
       round(control,6) AS control,
       round(free_delivery,6) AS free_delivery,
       round(difference,6) AS difference,
       round(relative_lift_pct,6) AS relative_lift_pct,
       round(ci95_low,6) AS ci95_low,round(ci95_high,6) AS ci95_high,
       p_value, n_control,n_free_delivery,
       CASE WHEN p_value IS NULL THEN 'NOT TESTED'
            WHEN section='01 Data/randomization checks' AND p_value<0.05 THEN 'SRM FLAG'
            WHEN section='01 Data/randomization checks' THEN 'NO SRM DETECTED'
            WHEN p_value<0.05 THEN 'SIGNIFICANT (unadjusted)'
            ELSE 'NOT SIGNIFICANT' END AS test_result,
       detail
FROM all_results
ORDER BY section,period,metric;
