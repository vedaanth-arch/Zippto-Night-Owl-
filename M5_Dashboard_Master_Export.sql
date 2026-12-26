-- Zippto Night Owl | M5 | DuckDB | Run the entire script in the dataset folder.
-- Creates one dashboard-ready CSV and returns a compact validation table.
-- Run in DuckDB, not the Power BI DAX query view.
-- Refunds are retained as negative event rows, attributed to their own timestamps.
-- This is PROVISIONAL for original-order-attributed net GMV/CM: verify the refund
-- linkage against the dataset README before publishing financial KPIs.
-- Night store costs: spread over delivered store-night orders. If there are
-- zero orders, retain cost-only rows split across 4 hours and assignment shares.
-- Group-specific fixed cost is an allocation, not a causal experiment outcome.

CREATE OR REPLACE TEMP TABLE m5_canonical AS
WITH raw AS (
    SELECT * FROM read_csv_auto('orders.csv', all_varchar=true)
), exact_dedup AS (
    SELECT DISTINCT * FROM raw
), business_records AS (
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
), conflicts AS (
    SELECT order_id FROM business_records GROUP BY order_id HAVING count(*)>1
)
SELECT * FROM business_records b
WHERE NOT EXISTS (SELECT 1 FROM conflicts c WHERE c.order_id=b.order_id);

CREATE OR REPLACE TEMP TABLE m5_assignments AS
SELECT customer_id, min(lower(trim(experiment_group))) AS experiment_group
FROM read_csv_auto('experiment_assignment.csv', all_varchar=true)
GROUP BY customer_id
HAVING customer_id IS NOT NULL
    AND count(DISTINCT lower(trim(experiment_group)))=1
    AND count(*) FILTER(WHERE lower(trim(experiment_group)) IN ('control','free_delivery'))=count(*);

CREATE OR REPLACE TEMP TABLE m5_stores AS
SELECT store_id,
       CASE
           WHEN lower(trim(city)) IN ('bengaluru','bangalore','blr') THEN 'Bengaluru'
           WHEN lower(trim(city)) IN ('mumbai','bombay','bom') THEN 'Mumbai'
           WHEN lower(trim(city)) IN ('gurugram','gurgaon','ggn') THEN 'Gurugram'
           WHEN lower(trim(city)) IN ('hyderabad','hyd') THEN 'Hyderabad'
       END AS city,
       try_cast(night_enabled AS BOOLEAN) AS night_enabled
FROM read_csv_auto('stores.csv',all_varchar=true);

CREATE OR REPLACE TEMP TABLE m5_rider_costs AS
SELECT try_cast(hour AS INTEGER) AS hour_ist,
       try_cast(rider_cost_per_order AS DOUBLE) AS rider_cost_per_order
FROM read_csv_auto('cost_rider_by_hour.csv', all_varchar=true);

CREATE OR REPLACE TEMP TABLE m5_params AS
SELECT gross_margin_on_goods::DOUBLE AS goods_rate,
       packaging_cost_per_order::DOUBLE AS packaging,
       night_store_cost_per_store_per_night_inr::DOUBLE AS store_night_cost,
       DATE '2026-09-28' AS launch_date,
       DATE '2026-11-23' AS last_night_date
FROM read_json_auto('cost_sheet.json');

-- One row per eligible store and observed full night, even with zero orders.
CREATE OR REPLACE TEMP TABLE m5_store_calendar AS
SELECT s.store_id,s.city, d.night_date::DATE AS night_date,p.store_night_cost
FROM m5_stores s CROSS JOIN m5_params p
CROSS JOIN LATERAL generate_series(p.launch_date,p.last_night_date,INTERVAL '1 day') d(night_date)
WHERE s.night_enabled=TRUE;

CREATE OR REPLACE TEMP TABLE m5_night_counts AS
SELECT store_id,created_at_ist::DATE AS night_date,count(*) AS n
FROM m5_canonical
WHERE status='DELIVERED' AND created_at_ist>=TIMESTAMP '2026-09-28'
  AND created_at_ist<TIMESTAMP '2026-11-24'
  AND extract(hour FROM created_at_ist)<4
GROUP BY store_id,night_date;

-- Duplicate dimension keys or incomplete costs could multiply rows or drop costs.
-- Stop instead of silently exporting such a model.
SELECT CASE WHEN
    (SELECT count(*) FROM m5_stores)=(SELECT count(DISTINCT store_id) FROM m5_stores)
    AND (SELECT count(*) FROM m5_stores WHERE city IS NULL OR night_enabled IS NULL)=0
    AND (SELECT count(*) FROM m5_rider_costs)=24
    AND (SELECT count(DISTINCT hour_ist) FROM m5_rider_costs)=24
    AND (SELECT count(*) FROM m5_rider_costs WHERE hour_ist NOT BETWEEN 0 AND 23
                    OR hour_ist IS NULL OR rider_cost_per_order IS NULL OR rider_cost_per_order<0)=0
    AND (SELECT count(*) FROM m5_params)=1
    AND (SELECT count(*) FROM m5_assignments)=42000
    AND (SELECT count(*) FROM m5_canonical)=335647
    AND (SELECT count(*) FROM m5_canonical WHERE city IS NULL OR created_at_ist IS NULL)=0
    AND (SELECT count(*) FROM m5_canonical WHERE status='DELIVERED'
         AND (gmv IS NULL OR discount IS NULL OR delivery_fee IS NULL OR delivered_minutes IS NULL OR promised_minutes IS NULL))=0
    AND (SELECT count(*) FROM m5_night_counts n LEFT JOIN m5_store_calendar c USING(store_id,night_date)
         WHERE c.store_id IS NULL)=0
    THEN 'PASSED' ELSE error('M5 validation failed. Check dimensions, canonical count, assignment coverage and store eligibility.') END AS precheck;

CREATE OR REPLACE TEMP TABLE m5_dashboard_fact AS
WITH assignment_weights AS (
    SELECT experiment_group,count(*)::DOUBLE/
           (SELECT count(*) FROM m5_assignments) AS weight
    FROM m5_assignments GROUP BY experiment_group
),
order_events AS (
    SELECT o.order_id, o.customer_id, o.store_id, o.rider_id, o.city,
           o.created_at_ist, o.created_at_ist::DATE AS order_date,
           extract(hour FROM o.created_at_ist)::INTEGER AS hour_ist,
           coalesce(a.experiment_group,'unassigned') AS experiment_group,
           o.status AS row_type,
           CASE WHEN o.status='DELIVERED' THEN 1 ELSE 0 END AS delivered_orders,
           CASE WHEN o.status='DELIVERED' AND o.delivered_minutes<=o.promised_minutes THEN 1 ELSE 0 END AS on_time_orders,
           CASE WHEN o.status='DELIVERED' THEN o.gmv ELSE 0 END::DOUBLE AS gross_gmv,
           CASE WHEN o.status='REFUNDED' THEN -o.gmv ELSE 0 END::DOUBLE AS refund_gmv,
           CASE WHEN o.status='DELIVERED' THEN o.discount ELSE 0 END::DOUBLE AS discount,
           CASE WHEN o.status='DELIVERED' THEN o.delivery_fee ELSE 0 END::DOUBLE AS delivery_fee,
           CASE WHEN o.status='DELIVERED' THEN p.packaging ELSE 0 END AS packaging_cost,
           CASE WHEN o.status='DELIVERED' THEN r.rider_cost_per_order ELSE 0 END AS rider_cost,
           CASE WHEN o.status='DELIVERED' AND c.store_id IS NOT NULL AND n.n>0
                THEN c.store_night_cost/n.n ELSE 0 END AS night_store_cost,
           CASE WHEN o.status='DELIVERED' THEN o.promised_minutes END AS promised_minutes,
           CASE WHEN o.status='DELIVERED' THEN o.delivered_minutes END AS delivered_minutes
    FROM m5_canonical o
    CROSS JOIN m5_params p
    LEFT JOIN m5_assignments a USING(customer_id)
    LEFT JOIN m5_rider_costs r ON extract(hour FROM o.created_at_ist)=r.hour_ist
    LEFT JOIN m5_store_calendar c ON c.store_id=o.store_id
        AND c.night_date=o.created_at_ist::DATE AND extract(hour FROM o.created_at_ist)<4
    LEFT JOIN m5_night_counts n ON n.store_id=o.store_id AND n.night_date=o.created_at_ist::DATE
    WHERE o.status IN ('DELIVERED','REFUNDED')
      AND o.created_at_ist<TIMESTAMP '2026-11-24'
),
zero_night_costs AS (
    SELECT NULL::VARCHAR AS order_id,NULL::VARCHAR AS customer_id,
           c.store_id,NULL::VARCHAR AS rider_id,c.city,
           c.night_date::TIMESTAMP+h.hour_ist*INTERVAL '1 hour' AS created_at_ist,
           c.night_date AS order_date,h.hour_ist::INTEGER AS hour_ist,
           a.experiment_group,'STORE_COST_ONLY' AS row_type,
           0 AS delivered_orders,0 AS on_time_orders,
           0.0 AS gross_gmv,0.0 AS refund_gmv,0.0 AS discount,0.0 AS delivery_fee,
           0.0 AS packaging_cost,0.0 AS rider_cost,
           c.store_night_cost/4.0*a.weight AS night_store_cost,
           NULL::DOUBLE AS promised_minutes,NULL::DOUBLE AS delivered_minutes
    FROM m5_store_calendar c
    LEFT JOIN m5_night_counts n USING(store_id,night_date)
    CROSS JOIN range(0,4) AS h(hour_ist)
    CROSS JOIN assignment_weights a
    WHERE coalesce(n.n,0)=0
),
ledger AS (
    SELECT * FROM order_events
    UNION ALL
    SELECT * FROM zero_night_costs
), calculated AS (
    SELECT l.*,
           CASE WHEN hour_ist<4 THEN 'Night' ELSE 'Day' END AS daypart,
           CASE WHEN hour_ist<4 THEN '00:00-04:00'
                WHEN hour_ist<6 THEN '04:00-06:00'
                WHEN hour_ist<22 THEN '06:00-22:00'
                ELSE '22:00-00:00' END AS hour_band,
           date_trunc('week',order_date)::DATE AS week_start,
           CASE WHEN order_date>=p.launch_date THEN 'Post-launch' ELSE 'Pre-launch' END AS launch_period,
           gross_gmv-refund_gmv AS net_gmv,
           p.goods_rate*(gross_gmv-refund_gmv-discount)+delivery_fee AS net_revenue
    FROM ledger l CROSS JOIN m5_params p
)
SELECT *,
       net_revenue-packaging_cost-rider_cost AS variable_contribution,
       net_revenue-packaging_cost-rider_cost-night_store_cost AS contribution_margin,
       'Refund event timestamp (provisional; verify original-order linkage)' AS financial_basis
FROM calculated;

-- Export. Do not upload/publish raw personal data; this file uses dataset IDs only.
-- If the SQL editor disallows COPY, run SELECT * FROM m5_dashboard_fact; export ALL rows.
COPY m5_dashboard_fact TO 'powerbi_dashboard_fact.csv' (FORMAT CSV, HEADER TRUE);

-- FINAL OUTPUT: send the result of this SELECT to validate the exported data.
SELECT 'canonical_records' AS metric,count(*)::VARCHAR AS result FROM m5_canonical
UNION ALL SELECT 'all_period_delivered',sum(delivered_orders)::VARCHAR FROM m5_dashboard_fact
UNION ALL SELECT 'post_launch_delivered',sum(delivered_orders)::VARCHAR FROM m5_dashboard_fact WHERE launch_period='Post-launch'
UNION ALL SELECT 'post_launch_night_delivered',sum(delivered_orders)::VARCHAR FROM m5_dashboard_fact WHERE launch_period='Post-launch' AND daypart='Night'
UNION ALL SELECT 'post_launch_day_delivered',sum(delivered_orders)::VARCHAR FROM m5_dashboard_fact WHERE launch_period='Post-launch' AND daypart='Day'
UNION ALL SELECT 'night_enabled_stores',count(*)::VARCHAR FROM m5_stores WHERE night_enabled=TRUE
UNION ALL SELECT 'scheduled_store_nights',count(*)::VARCHAR FROM m5_store_calendar
UNION ALL SELECT 'zero_order_store_nights',count(*)::VARCHAR FROM m5_store_calendar c LEFT JOIN m5_night_counts n USING(store_id,night_date) WHERE coalesce(n.n,0)=0
UNION ALL SELECT 'all_night_store_cost',round(sum(night_store_cost),2)::VARCHAR FROM m5_dashboard_fact
UNION ALL SELECT 'control_assigned',count(*)::VARCHAR FROM m5_assignments WHERE experiment_group='control'
UNION ALL SELECT 'free_delivery_assigned',count(*)::VARCHAR FROM m5_assignments WHERE experiment_group='free_delivery'
UNION ALL SELECT 'unassigned_post_launch_delivered',coalesce(sum(delivered_orders),0)::VARCHAR FROM m5_dashboard_fact WHERE launch_period='Post-launch' AND experiment_group='unassigned'
UNION ALL SELECT 'night_rider_cost',round(sum(rider_cost),2)::VARCHAR FROM m5_dashboard_fact WHERE launch_period='Post-launch' AND daypart='Night'
UNION ALL SELECT 'night_gross_GMV',round(sum(gross_gmv),2)::VARCHAR FROM m5_dashboard_fact WHERE launch_period='Post-launch' AND daypart='Night'
UNION ALL SELECT 'night_refund_event_GMV_PROVISIONAL',round(sum(refund_gmv),2)::VARCHAR FROM m5_dashboard_fact WHERE launch_period='Post-launch' AND daypart='Night'
UNION ALL SELECT 'night_CM_per_order_PROVISIONAL',round(sum(contribution_margin)/nullif(sum(delivered_orders),0),2)::VARCHAR FROM m5_dashboard_fact WHERE launch_period='Post-launch' AND daypart='Night'
UNION ALL SELECT 'day_CM_per_order_PROVISIONAL',round(sum(contribution_margin)/nullif(sum(delivered_orders),0),2)::VARCHAR FROM m5_dashboard_fact WHERE launch_period='Post-launch' AND daypart='Day'
UNION ALL SELECT 'refund_order_id_examples',string_agg(order_id,', ' ORDER BY order_id) FROM (SELECT order_id FROM m5_canonical WHERE status='REFUNDED' ORDER BY order_id LIMIT 8)
UNION ALL SELECT 'exported_rows',count(*)::VARCHAR FROM m5_dashboard_fact
UNION ALL SELECT 'export_path','powerbi_dashboard_fact.csv';
