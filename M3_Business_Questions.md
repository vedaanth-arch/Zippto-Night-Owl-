[← Project overview](../README.md) · [M1 Data Quality](M1_Data_Quality.md) · [M2 Unit Economics](M2_Unit_Economics.md)

# M3 — The 12 Business Questions

**Zippto Night Owl · India AI Open 2026 · Data Analyst (Gen AI)**

**Version 0.1 — Clickable Bento prototype.** Review the 12 answers in one glance; click any question to reach its SQL, output, explanation and validation. All 12 queries live in this document.

## Business answers at a glance

> **Reading guide:** ✓ = supported by supplied M1 query output; ~ = previously reported or derived, pending source-level rerun; … = not yet available. Bars are lightweight Markdown/text visuals. Each comparison uses its own scale. Empty/dashed values indicate missing evidence, never a measured zero.

<table>
<tr>
<td width="25%" valign="top">
<a href="#q01"><strong>Q01 · DELIVERED ORDERS</strong><br><br><strong>316,981</strong><br>✓ All 16 weeks<br><br>Delivered share<br>█████████▍ 94.44%<br>of 335,647 canonical records</a><br><br><sub>Count delivered IDs</sub><br><a href="#q01">View SQL &amp; output →</a>
</td>
<td width="25%" valign="top">
<a href="#q02"><strong>Q02 · NET GMV BY CITY</strong><br><br><strong>Pending</strong><br>… Ranked city totals<br><br>1. —<br>2. —<br>3. —<br>4. —</a><br><br><sub>Rank signed net GMV</sub><br><a href="#q02">View SQL &amp; output →</a>
</td>
<td width="25%" valign="top">
<a href="#q03"><strong>Q03 · NIGHT SHARE</strong><br><br><strong>16.89%</strong><br>✓ Since launch<br><br>██░░░░░░░░<br>Night 29,343<br>Day 144,383</a><br><br><sub>IST hour classification</sub><br><a href="#q03">View SQL &amp; output →</a>
</td>
<td width="25%" valign="top">
<a href="#q04"><strong>Q04 · AVERAGE ORDER VALUE</strong><br><br><strong>₹475.08 / ₹575.30</strong><br>~ Night / day<br><br>Night ████████<br>Day&nbsp;&nbsp; ██████████</a><br><br><sub>Gross GMV ÷ orders</sub><br><a href="#q04">View SQL &amp; output →</a>
</td>
</tr>
<tr>
<td width="25%" valign="top">
<a href="#q05"><strong>Q05 · ON-TIME DELIVERY</strong><br><br><strong>80.31% / 66.58%</strong><br>~ Night / day<br><br>N ████████░░<br>D ███████░░░</a><br><br><sub>Actual ≤ promised minutes</sub><br><a href="#q05">View SQL &amp; output →</a>
</td>
<td width="25%" valign="top">
<a href="#q06"><strong>Q06 · CM PER ORDER</strong><br><br><strong>−₹25.62 / +₹94.80</strong><br>~ Night / day<br><br>Night ◀███ │<br>Day&nbsp;&nbsp;&nbsp;&nbsp; │ ██████████▶</a><br><br><sub>Revenue less applicable costs</sub><br><a href="#q06">View SQL &amp; output →</a>
</td>
<td width="25%" valign="top">
<a href="#q07"><strong>Q07 · WORST NIGHT CITY</strong><br><br><strong>Hyderabad</strong><br>~ −₹56.49/order<br><br>HYD ██████████<br>GUR █████████▊<br>MUM ██▍<br>BLR █</a><br><br><sub>Loss magnitude per order</sub><br><a href="#q07">View SQL &amp; output →</a>
</td>
<td width="25%" valign="top">
<a href="#q08"><strong>Q08 · NIGHT REPEAT RATE</strong><br><br><strong>85.72%</strong><br>~ Repeat purchasers<br><br>█████████░<br>7,687 / 8,968<br>night customers</a><br><br><sub>2+ delivered night orders</sub><br><a href="#q08">View SQL &amp; output →</a>
</td>
</tr>
<tr>
<td width="25%" valign="top">
<a href="#q09"><strong>Q09 · REFUNDED GMV RATE</strong><br><br><strong>2.72% / ≈1.81%</strong><br>~ Night / day<br><br>Night ██████████<br>Day&nbsp;&nbsp; ███████</a><br><br><sub>Refund value ÷ gross GMV</sub><br><a href="#q09">View SQL &amp; output →</a>
</td>
<td width="25%" valign="top">
<a href="#q10"><strong>Q10 · DUPLICATE ROWS REMOVED</strong><br><br><strong>3,691</strong><br>✓ Sequential removals<br><br>Exact 1,133 ████<br>Remaining 2,558 ██████████<br>Raw excess IDs: 3,702</a><br><br><sub>Exclude tests separately</sub><br><a href="#q10">View SQL &amp; output →</a>
</td>
<td width="25%" valign="top">
<a href="#q11"><strong>Q11 · RAW UTC ROWS</strong><br><br><strong>102,224</strong><br>✓ 30.04% of raw data<br><br>███░░░░░░░<br>UTC 102,224<br>Local 238,025</a><br><br><sub>Inspect original timestamp text</sub><br><a href="#q11">View SQL &amp; output →</a>
</td>
<td width="25%" valign="top">
<a href="#q12"><strong>Q12 · FREE DELIVERY LIFT</strong><br><br><strong>+14.85%</strong><br>~ Night orders per user<br><br>Free 0.7467 ██████████<br>Control 0.6501 █████████</a><br><br><sub>All assigned users included</sub><br><a href="#q12">View SQL &amp; output →</a>
</td>
</tr>
</table>

**Scope:** All-period Q1; raw-data checks Q10 and Q11; all other questions use delivered orders placed since 28 September 2026, 00:00 IST. Night = 00:00 inclusive to 04:00 exclusive. Data observed through 23 November 2026, 05:03:47 IST. Daytime fixed costs are not included in the preliminary M2 day margin.

**Evidence note:** The prototype uses the latest M1 canonical counts, the internally reconciling M2/CFO baseline and the prior Growth report. A short query below is a reproducible candidate or extracted calculation, not a claim that we just executed it. Q2 is not populated until we have the ranked city net-GMV output. All ~ metrics must be confirmed against the exact competition definitions before submission.

---

## Shared query setup

Use DuckDB. The raw data is read from `orders.csv`. Build `canonical_orders` using the shared canonical normalization/deduplication SQL in [M1](M1_Data_Quality.md#shared-sql-prefix), materializing the final SELECT:

```sql
-- Prepend CREATE TEMP TABLE canonical_orders AS before M1's WITH block;
-- finish the CTE chain with:
SELECT * FROM canonical;
```

All queries below reference the same canonical data. Create this reusable post-launch view:

```sql
CREATE OR REPLACE TEMP VIEW delivered_since_launch AS
SELECT *,
       CASE WHEN EXTRACT(HOUR FROM created_at_ist) < 4
            THEN 'Night' ELSE 'Day' END AS daypart
FROM canonical_orders
WHERE status = 'DELIVERED'
  AND created_at_ist >= TIMESTAMP '2026-09-28 00:00:00';
```

For Q2 and Q9, first validate the original-order refund linkage as described in [M2 source-level SQL](M2_Unit_Economics.md#source-level-sql-for-final-validation). The following is a proposed contract for the validated mapping: `refund_to_order(refund_order_id, original_order_id)`; one mapping per canonical refund to an existing delivered order. Actual linkage keys have not been verified. Confirm the brief's refund attribution/cutoff rule. The query adopts original delivered-order date and city attribution, with refunds observed within the dataset.

```sql
CREATE OR REPLACE TEMP VIEW delivered_finance AS
WITH refund_totals AS (
    SELECT m.original_order_id,
           SUM(r.gmv) AS signed_refund_gmv
    FROM refund_to_order m
    JOIN canonical_orders r ON r.order_id = m.refund_order_id
    WHERE r.status = 'REFUNDED'
    GROUP BY m.original_order_id
)
SELECT d.*, COALESCE(r.signed_refund_gmv,0) AS signed_refund_gmv
FROM delivered_since_launch d
LEFT JOIN refund_totals r ON r.original_order_id = d.order_id;
```

For Q6/Q7, materialize the source-level city × hour financial result in [M2](M2_Unit_Economics.md#source-level-sql-for-final-validation) as `costed_city_hour` after cost, refund and calendar prechecks are passed. Required columns: `city, daypart, orders, final_cm`. Do not discard zero-order store-hour cost cells.

For Q12, inspect and normalize the actual experiment assignment CSV headers into `assignments(customer_id, experiment_group)`, with group labels `control` and `free_delivery`. It must have one row per assigned customer; no duplicate, conflicting, missing or unknown group assignments. Do not drop non-ordering customers.

```sql
DESCRIBE SELECT * FROM read_csv_auto('experiment_assignment.csv');
SELECT * FROM read_csv_auto('experiment_assignment.csv') LIMIT 5;
```

**Important:** Views described here are logical prerequisites; they are not assumed to exist already in your database. Missing input views cause catalog errors until you create them. No invented refund keys or experiment column names are used.

---

## Q01

**How many delivered orders are there after cleaning (all 16 weeks)?**

**Answer:** 316,981.

<details>
<summary>SQL query</summary>

```sql
SELECT COUNT(*) AS delivered_orders
FROM canonical_orders
WHERE status = 'DELIVERED';
```

</details>

| Status | Canonical records |
|---|---:|
| Delivered | **316,981** |
| Cancelled | 8,661 |
| Refunded | 10,005 |
| Total | 335,647 |

**Explanation:** Count only delivered records after deduplication and test exclusion, without restricting the time window to the launch date.

**Validation:** Counts reconcile to M1 and final duplicate IDs = 0.

[↑ Back to Bento grid](#business-answers-at-a-glance)

## Q02

**Net GMV (GMV minus refunds) by city since launch, ranked.**

**Answer:** Pending the source-level refund-linked city aggregation.

<details>
<summary>SQL query — requires the shared delivered_finance view</summary>

```sql
WITH city_totals AS (
    SELECT city, SUM(gmv) AS gross_gmv,
           SUM(signed_refund_gmv) AS signed_refund_gmv,
           SUM(gmv + signed_refund_gmv) AS net_gmv
    FROM delivered_finance
    GROUP BY city
)
SELECT RANK() OVER (ORDER BY net_gmv DESC) AS city_rank,
       city, ROUND(gross_gmv,2) AS gross_gmv,
       ROUND(signed_refund_gmv,2) AS signed_refund_gmv,
       ROUND(net_gmv,2) AS net_gmv
FROM city_totals
ORDER BY city_rank, city;
```

</details>

| Rank | City | Net GMV (₹) |
|---:|---|---:|
| 1 | Pending | — |
| 2 | Pending | — |
| 3 | Pending | — |
| 4 | Pending | — |

**Explanation:** Add the signed negative refund value to original delivered GMV; do not subtract a negative refund twice. Rank the four normalized cities by the resulting net value.

**Validation:** Confirm the refund linkage, city join and cohort attribution; total city net GMV must equal the all-city net GMV on identical scope.

[↑ Back to Bento grid](#business-answers-at-a-glance)

## Q03

**Share of orders since launch that are night orders (%).**

**Answer:** 16.89%.

<details>
<summary>SQL query</summary>

```sql
SELECT COUNT(*) FILTER (WHERE daypart = 'Night') AS night_orders,
       COUNT(*) AS delivered_since_launch,
       ROUND(100.0 * COUNT(*) FILTER (WHERE daypart = 'Night')
             / NULLIF(COUNT(*),0),2) AS night_share_pct
FROM delivered_since_launch;
```

</details>

| Night orders | All delivered orders since launch | Night share |
|---:|---:|---:|
| 29,343 | 173,726 | **16.89%** |

**Explanation:** Correct timestamps to IST first. Divide delivered night orders by all delivered post-launch orders.

**Validation:** Day 144,383 + night 29,343 = 173,726 (M1).

[↑ Back to Bento grid](#business-answers-at-a-glance)

## Q04

**Average order value (GMV) of night and of day orders since launch.**

**Answer (reported):** Night ₹475.08; day ₹575.30.

<details>
<summary>SQL query</summary>

```sql
SELECT daypart, COUNT(*) AS delivered_orders,
       ROUND(SUM(gmv),2) AS gross_gmv,
       ROUND(AVG(gmv),2) AS gross_aov
FROM delivered_since_launch
GROUP BY daypart ORDER BY daypart;
```

</details>

| Daypart | Gross AOV (₹) |
|---|---:|
| Night | 475.08 |
| Day | 575.30 |

**Explanation:** Gross AOV uses delivered-order GMV before refund adjustments and discounts. It is not modeled Zippto revenue/order.

**Validation:** Night AOV is consistent with reported gross GMV ₹13,940,154.26 divided by 29,343. Run the query to confirm both groups on the final baseline.

[↑ Back to Bento grid](#business-answers-at-a-glance)

## Q05

**On-time % (delivered within promised minutes) for night and day orders since launch.**

**Answer (reported):** Night 80.31%; day 66.58%.

<details>
<summary>SQL query</summary>

```sql
SELECT daypart, COUNT(*) AS delivered_orders,
       COUNT(*) FILTER (
         WHERE delivered_minutes <= promised_minutes
       ) AS on_time_orders,
       COUNT(*) FILTER (
         WHERE delivered_minutes IS NULL OR promised_minutes IS NULL
       ) AS missing_duration,
       ROUND(100.0 * COUNT(*) FILTER (
         WHERE delivered_minutes <= promised_minutes
       ) / NULLIF(COUNT(*),0),2) AS on_time_pct
FROM delivered_since_launch
GROUP BY daypart ORDER BY daypart;
```

</details>

| Daypart | On-time rate |
|---|---:|
| Night | 80.31% |
| Day | 66.58% |

**Explanation:** Count successful deliveries whose actual duration is no greater than their promised duration.

**Validation:** M1 reported zero missing delivered-order durations or invalid/missing promised durations. CFO report counted 23,566 on-time night orders. Confirm the day numerator and exact rates from a fresh run.

[↑ Back to Bento grid](#business-answers-at-a-glance)

## Q06

**Contribution margin per order for night and day orders since launch.**

**Answer (preliminary):** Night −₹25.62; day +₹94.80 per delivered order.

<details>
<summary>SQL query — requires M2's validated costed_city_hour output</summary>

```sql
SELECT daypart, SUM(orders) AS delivered_orders,
       ROUND(SUM(final_cm),2) AS total_contribution,
       ROUND(SUM(final_cm)/NULLIF(SUM(orders),0),2) AS cm_per_order
FROM costed_city_hour
GROUP BY daypart ORDER BY daypart;
```

</details>

| Daypart | Modeled CM / order (₹) |
|---|---:|
| Night | **−25.62** |
| Day | +94.80 |

**Explanation:** Revenue after refund/discount adjustments, less rider, packaging and applicable night-store costs. Fixed cost cells with zero orders still count in total cost. Daytime fixed expenses are not included.

**Validation:** M2 reported −₹751,693.05 / 29,343 for night and ₹13,688,225.55 / 144,383 for day; both reconcile arithmetically. Original cost parameters, refund treatment and costed cells must be verified.

[↑ Back to Bento grid](#business-answers-at-a-glance)

## Q07

**Which city has the most negative contribution margin per night order?**

**Answer (preliminary):** Hyderabad at −₹56.49/order.

<details>
<summary>SQL query — requires M2's validated costed_city_hour output</summary>

```sql
WITH city_night AS (
    SELECT city, SUM(orders) AS delivered_orders,
           SUM(final_cm) AS total_cm,
           SUM(final_cm)/NULLIF(SUM(orders),0) AS cm_per_order
    FROM costed_city_hour WHERE daypart = 'Night'
    GROUP BY city
)
SELECT city, delivered_orders, ROUND(total_cm,2) AS total_cm,
       ROUND(cm_per_order,2) AS cm_per_order
FROM city_night
ORDER BY cm_per_order ASC NULLS LAST;
```

</details>

| City | Night CM/order (₹) |
|---|---:|
| Hyderabad | **−56.49** |
| Gurugram | −55.24 |
| Mumbai | −13.36 |
| Bengaluru | −5.61 |

**Explanation:** Rank on margin per delivered night order, not total city loss. Gurugram has the largest total modeled loss in the same baseline, which is a different question.

**Validation:** The M2 city's order counts and contribution totals reconcile to national night totals; the costed city-hour query still needs source verification.

[↑ Back to Bento grid](#business-answers-at-a-glance)

## Q08

**Night repeat rate: of customers with a night order since launch, what % placed 2 or more?**

**Answer (derived from reported counts):** 85.72%.

<details>
<summary>SQL query</summary>

```sql
WITH night_customers AS (
    SELECT customer_id, COUNT(*) AS night_orders
    FROM delivered_since_launch
    WHERE daypart = 'Night'
    GROUP BY customer_id
)
SELECT COUNT(*) AS unique_night_customers,
       COUNT(*) FILTER (WHERE night_orders >= 2) AS repeat_customers,
       ROUND(100.0 * COUNT(*) FILTER (WHERE night_orders >= 2)
         / NULLIF(COUNT(*),0),2) AS repeat_rate_pct
FROM night_customers;
```

</details>

| Unique night customers | Repeat customers | Repeat rate |
|---:|---:|---:|
| 8,968 | 7,687 | **85.72%** |

**Explanation:** Restrict the denominator to customers with at least one delivered night order. Count customers with two or more such orders, including multiple orders on the same night (the question does not require different calendar nights).

**Validation:** The supplied counts reconcile to 85.72%; confirm both counts on canonical delivered records.

[↑ Back to Bento grid](#business-answers-at-a-glance)

## Q09

**Refund rate (refunded GMV as % of GMV) for night and day orders since launch.**

**Answer (preliminary):** Night 2.72%; day approximately 1.81%.

<details>
<summary>SQL query — requires the shared delivered_finance view</summary>

```sql
SELECT daypart, ROUND(SUM(gmv),2) AS gross_gmv,
       ROUND(-SUM(signed_refund_gmv),2) AS refunded_gmv,
       ROUND(100.0 * (-SUM(signed_refund_gmv))
         / NULLIF(SUM(gmv),0),2) AS refunded_gmv_pct
FROM delivered_finance
GROUP BY daypart ORDER BY daypart;
```

</details>

| Daypart | Gross GMV (₹) | Refund GMV magnitude (₹) | Rate |
|---|---:|---:|---:|
| Night | 13,940,154.26 | 378,998.28 | 2.72% |
| Day | Not yet confirmed here | 1,503,782.75 | ≈1.81% |

**Explanation:** The required metric is the value of refunded GMV divided by delivered gross GMV, not the percentage of orders that received refunds.

**Validation:** Night ratio is derived from reported aggregates. Day ratio is an approximation using reported day AOV ₹575.30 × 144,383 orders as the gross GMV estimate. Both refund-linked denominators and the correct attribution rule must be rerun before publication.

[↑ Back to Bento grid](#business-answers-at-a-glance)

## Q10

**How many duplicate order rows did you remove?**

**Answer:** 3,691 in the actual sequential M1 cleaning pipeline. The raw excess-ID count is 3,702 before test exclusion; retain both definitions until answer-key interpretation is confirmed.

<details>
<summary>SQL query</summary>

```sql
WITH raw AS (
    SELECT * FROM read_csv_auto('orders.csv', all_varchar = true)
),
exact_dedup AS (SELECT DISTINCT * FROM raw),
non_test AS (
    SELECT * FROM exact_dedup WHERE TRY_CAST(is_test AS BOOLEAN) = FALSE
)
SELECT
    (SELECT COUNT(*) - COUNT(DISTINCT order_id) FROM raw)
        AS raw_excess_order_id_rows,
    (SELECT COUNT(*) FROM raw) -
    (SELECT COUNT(*) FROM exact_dedup) AS exact_duplicates_removed,
    (SELECT COUNT(*) FROM non_test) -
    (SELECT COUNT(DISTINCT order_id) FROM non_test)
        AS remaining_redundant_non_test_rows,
    (SELECT COUNT(*) FROM raw) -
    (SELECT COUNT(*) FROM exact_dedup) +
    (SELECT COUNT(*) FROM non_test) -
    (SELECT COUNT(DISTINCT order_id) FROM non_test)
        AS sequential_duplicates_removed;
```

</details>

| Stage | Duplicate rows |
|---|---:|
| Raw excess ID rows | 3,702 |
| Exact copies removed | 1,133 |
| Remaining redundant non-test rows removed | 2,558 |
| **Sequential total removed as duplicates** | **3,691** |

**Explanation:** 911 test rows were excluded after exact deduplication, including repeated test IDs. Exact copies and subsequently removed non-test ID rows are disjoint; do not count the same row twice.

**Validation:** 340,249 − 1,133 − 911 − 2,558 = 335,647. Zero unresolved canonical business conflicts and zero remaining duplicate IDs in M1.

[↑ Back to Bento grid](#business-answers-at-a-glance)

## Q11

**How many raw rows have timestamps in UTC?**

**Answer:** 102,224.

<details>
<summary>SQL query</summary>

```sql
WITH raw AS (
    SELECT * FROM read_csv_auto('orders.csv', all_varchar = true)
)
SELECT COUNT(*) AS raw_rows,
       COUNT(*) FILTER (
         WHERE REGEXP_MATCHES(
           TRIM(created_at), '(Z|[+]00:00|[+]0000)$'
         )
       ) AS original_utc_rows
FROM raw;
```

</details>

| Raw rows | UTC strings | Local strings |
|---:|---:|---:|
| 340,249 | **102,224** | 238,025 |

**Explanation:** Inspect raw timestamp strings before type conversion. Imported TIMESTAMPTZ values cannot reliably preserve the original source representation.

**Validation:** M1 raw-CSV timestamp audit confirmed the UTC/local split and zero missing timestamps.

[↑ Back to Bento grid](#business-answers-at-a-glance)

## Q12

**Experiment: night orders per assigned user in free-delivery and control groups since launch, and the % lift.**

**Answer (derived from reported counts):** Free delivery 0.7467 orders/user; control 0.6501; +14.85% lift.

<details>
<summary>SQL query — requires unique and validated assignments</summary>

```sql
WITH night_by_user AS (
    SELECT customer_id, COUNT(*) AS night_orders
    FROM delivered_since_launch
    WHERE daypart = 'Night'
    GROUP BY customer_id
),
group_metrics AS (
    SELECT a.experiment_group,
           COUNT(*) AS assigned_users,
           SUM(COALESCE(n.night_orders,0)) AS night_orders,
           SUM(COALESCE(n.night_orders,0))::DOUBLE
             / NULLIF(COUNT(*),0) AS orders_per_user
    FROM assignments a
    LEFT JOIN night_by_user n ON n.customer_id = a.customer_id
    GROUP BY a.experiment_group
),
control AS (
    SELECT orders_per_user AS control_rate
    FROM group_metrics WHERE experiment_group = 'control'
)
SELECT g.experiment_group, assigned_users, night_orders,
       ROUND(orders_per_user,4) AS orders_per_user,
       ROUND(100.0 * (orders_per_user / NULLIF(control_rate,0) - 1),2)
           AS lift_vs_control_pct
FROM group_metrics g CROSS JOIN control
ORDER BY g.experiment_group;
```

</details>

| Group | Assigned users | Delivered night orders | Orders/user |
|---|---:|---:|---:|
| Control | 20,902 | 13,589 | 0.6501 |
| Free delivery | 21,098 | 15,754 | 0.7467 |
| **Lift** | | | **+14.85%** |

**Explanation:** The denominator is every assigned customer, including those who placed zero night orders. Lift uses unrounded group means: (treatment/control − 1) × 100.

**Validation:** Prior Growth report's night group counts sum to 29,343 and assigned groups sum to 42,000. Recomputing lift from the unrounded rates gives 14.8549978%, which rounds to 14.85%; the earlier report showed 14.86%. Confirm unique assignment keys, group labels and post-launch counts. Full inference, confidence intervals and novelty effect belong in M4.

[↑ Back to Bento grid](#business-answers-at-a-glance)

---

## Finalization checklist

- [ ] Run Q2 with the verified refund mapping and rank all four cities.
- [ ] Rerun Q4/Q5/Q8 on the final canonical order table.
- [ ] Verify original cost model, refund linkage and Q6/Q7 city-hour aggregates.
- [ ] Confirm exact day/night gross GMV and refund totals for Q9.
- [ ] Resolve Q10 definition against the competition brief.
- [ ] Verify Q12 assignment schema, one row per assigned customer and zero-order inclusion.
- [ ] Replace all provisional tile figures, then optionally render a high-resolution composite PNG.

**Design:** One self-contained Markdown document; no separate SQL per question. Each tile links to the corresponding anchor and every investigation links back to the top. The grid uses HTML table structure and text micro-charts rather than an image map, so links work in a GitHub-rendered README/Markdown context. The image-free layout avoids external chart requests; a later PNG can provide richer styling but a single flattened image cannot offer 12 separate reliable Markdown click targets.

**Sources:** [M1](M1_Data_Quality.md), [M2](M2_Unit_Economics.md), CFO financial investigation report and Growth Team analysis report (23 December 2026). No performance benchmarks are asserted.

[↑ Back to Bento grid](#business-answers-at-a-glance) · [← Project overview](../README.md)
