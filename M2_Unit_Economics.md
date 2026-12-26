[← Project overview](../README.md) · [← M1 Data Quality](M1_Data_Quality.md)

# M2 — Unit Economics

**Zippto Night Owl | India AI Open 2026 | Data Analyst (Gen AI)**

**Business question:** Are midnight-to-4 AM deliveries generating positive contribution margin?

## Executive summary

![Zippto Night Owl executive unit economics summary](../assets/M2_Executive_Summary.png)

| Night contribution / order | Contribution margin | Total night contribution |
|---:|---:|---:|
| **−₹25.62** | **−23.11%** | **−₹7,51,693.05** |

**CFO verdict:** Supported by the **preliminary cost model**. The average night order generates ₹45.87 of positive variable contribution, but the modeled fixed night-store cost burden of ₹71.49 per order makes overall contribution negative. Demand exists; the operating model does not recover its allocated costs.

| Key question | Answer | Explore |
|---|---|---|
| How much does Zippto earn? | ₹32.53 lakh modeled night revenue | [Revenue](#q2-revenue-model) |
| What drives the loss? | ₹20.98 lakh fixed night-store cost | [Cost model](#q3-operating-cost-model) |
| How do nights compare with day? | −₹25.62 vs +₹94.80 per order (day excludes daytime fixed cost) | [Comparison](#q5-night-versus-day) |
| Worst city per night order? | Hyderabad: −₹56.49/order | [City profitability](#q6-city-profitability) |
| How does demand vary by hour? | 71.83% before 02:00 IST | [Hourly profitability](#q7-hourly-profitability) |
| What demand is required to break even? | 45,732 orders, about 55.85% growth | [Break-even](#q8-break-even-and-sensitivity) |

**Evidence status:** M1's delivered-order denominator is verified by the supplied final validation output. Financial amounts are from the internally reconciling CFO investigation report and its earlier daypart output, not a fresh database run. Original cost rates, refund matching/attribution and a city × hour costed result still need source-level verification. The visual and report therefore use a **preliminary** label; do not treat them as an independently audited or final M2 submission.

**Scope:** 28 September 2026, 00:00 IST, through the observed 23 November 2026, 05:03:47 IST. Night = 00:00 inclusive through 04:00 exclusive; day = all other hours. The model assumes 57 complete night windows, 16 night-enabled stores and four launch cities. The final observed daytime portion is incomplete.

## Navigation

[Scope](#q1-analysis-scope) · [Revenue](#q2-revenue-model) · [Costs](#q3-operating-cost-model) · [Waterfall](#q4-contribution-margin) · [Day comparison](#q5-night-versus-day) · [Cities](#q6-city-profitability) · [Hours](#q7-hourly-profitability) · [Break-even](#q8-break-even-and-sensitivity) · [Decision](#q9-business-recommendation) · [Validation](#validation-and-exceptions) · [Source-level SQL](#source-level-sql-for-final-validation) · [Python chart](#reproduce-the-executive-image)

The investigation format follows M1: **Question → Solution → Query → Output → Explanation → Validation**. Expand SQL only when needed.

### Q1. Analysis scope

**Question:** Which transactions belong to the post-launch economics analysis?

**Solution:** Use M1's canonical, non-test orders; include delivered transactions since launch and classify using normalized IST order placement time. Link eligible refund adjustments separately rather than counting refund rows as delivered orders.

<details>
<summary>Query — use the M1 shared CTE prefix</summary>

Copy the shared SQL prefix in M1, then append:

```sql
SELECT CASE WHEN EXTRACT(HOUR FROM created_at_ist) < 4
            THEN 'Night' ELSE 'Day' END AS daypart,
       COUNT(*) AS delivered_orders,
       ROUND(SUM(gmv), 2) AS gross_gmv,
       ROUND(AVG(gmv), 2) AS gross_aov
FROM canonical
WHERE status = 'DELIVERED'
  AND created_at_ist >= TIMESTAMP '2026-09-28 00:00:00'
GROUP BY daypart;
```

</details>

**Output**

| Daypart | Delivered orders | Share |
|---|---:|---:|
| Night | 29,343 | 16.89% |
| Day | 144,383 | 83.11% |
| **Total** | **173,726** | **100%** |

**Explanation:** The delivered-order denominator excludes refunded-status rows, cancellations and tests. Refunds affect financial value through their matched adjustments.

**Validation:** M1 independently supplied the same 29,343 night and 144,383 day counts. The shortened AOV query above has not been separately run.

### Q2. Revenue model

**Question:** How much revenue does Zippto retain from night orders?

**Solution:** Use the preliminary commercial model: adjusted GMV = delivered GMV + signed refund GMV. Goods revenue = 22% × (adjusted GMV − discounts). Add delivery fees to obtain modeled revenue. Verify the 22% rate and any refund-related fee/discount reversals against the original brief.

<details>
<summary>Query — reconcile the reported aggregate revenue</summary>

```sql
WITH reported AS (
    SELECT 13940154.26::DECIMAL(18,2) AS delivered_gmv,
           -378998.28::DECIMAL(18,2) AS signed_refund_gmv,
           318078.94::DECIMAL(18,2) AS discounts,
           339725.00::DECIMAL(18,2) AS delivery_fees
)
SELECT delivered_gmv + signed_refund_gmv AS adjusted_gmv,
       ROUND(0.22 * (delivered_gmv + signed_refund_gmv - discounts), 2)
           AS modeled_goods_revenue,
       ROUND(0.22 * (delivered_gmv + signed_refund_gmv - discounts)
             + delivery_fees, 2) AS modeled_revenue
FROM reported;
```

This is an arithmetic check of supplied aggregates, not the source order/refund join. See [source-level SQL](#source-level-sql-for-final-validation) for its required inputs.

</details>

**Output**

| Revenue bridge | Amount (₹) |
|---|---:|
| Delivered gross GMV | 13,940,154.26 |
| Signed refund adjustments | −378,998.28 |
| Adjusted GMV | 13,561,155.98 |
| Discounts | −318,078.94 |
| Goods revenue (22% of discounted adjusted GMV) | 2,913,476.95 |
| Delivery fees | 339,725.00 |
| **Modeled net revenue** | **3,253,201.95** |

**Explanation:** Gross AOV is about ₹475.08; retained revenue is only ₹110.87 per delivered night order. GMV is not Zippto's revenue.

**Validation:** The revenue bridge reconciles arithmetically to the reported total. Refunded GMV / delivered gross GMV = 2.72% for night under this attribution model; this is a value-based rate, not the originally reported refund-order count rate of 4.62%.

### Q3. Operating cost model

**Question:** What does it cost to process and support a night order?

**Solution:** Separate variable fulfillment costs from fixed store-night expenses. Create a calendar of all 16 eligible stores over the assumed 57 nights, regardless of orders. Apply the verified cost sheet by hour; do not derive operating days solely from order activity.

<details>
<summary>Query — check the assumed calendar and expense model</summary>

```sql
WITH calendar AS (
    SELECT CAST(d AS DATE) AS night_date
    FROM generate_series(
        DATE '2026-09-28', DATE '2026-11-23', INTERVAL '1 day'
    ) AS t(d)
),
eligible_stores AS (
    SELECT DISTINCT store_id
    FROM read_csv_auto('stores.csv')
    WHERE TRY_CAST(night_enabled AS BOOLEAN) = TRUE
)
SELECT COUNT(*) AS store_nights,
       COUNT(DISTINCT store_id) AS stores,
       COUNT(DISTINCT night_date) AS nights,
       COUNT(*) * 2300 AS modeled_fixed_cost
FROM eligible_stores CROSS JOIN calendar;
```

The cost of ₹2,300 per eligible store-night and the availability of every store on every date are assumptions from the earlier CFO analysis. Confirm the actual store schedule and CSV column names before running.

</details>

**Output**

| Expense | Preliminary parameter | Total (₹) | Per order (₹) |
|---|---:|---:|---:|
| Rider cost | ₹58/night order | 1,701,894.00 | 58.00 |
| Packaging | ₹7/order | 205,401.00 | 7.00 |
| Night stores | 16 × 57 × ₹2,300 | 2,097,600.00 | 71.49 |
| **Total** | | **4,004,895.00** | **136.49** |

**Explanation:** Fixed night stores account for approximately 52.38% of modeled operating expense. They incur costs even on nights with zero deliveries.

**Validation:** 912 assumed store-nights produce ₹2,097,600 fixed expense; total modeled costs reconcile to ₹4,004,895. Actual calendar, costs and store eligibility require source verification.

### Q4. Contribution margin

**Question:** Are night orders margin-positive after their attributable modeled costs?

**Solution:** Subtract packaging and rider costs from modeled revenue, then subtract incremental night-store costs. Divide by delivered order count for CM/order and by modeled net revenue for CM%.

<details>
<summary>Query — reproduce headline arithmetic from reported aggregates</summary>

```sql
WITH reported AS (
    SELECT 29343 AS orders,
           3253201.95::DECIMAL(18,2) AS revenue,
           205401::DECIMAL(18,2) AS packaging,
           1701894::DECIMAL(18,2) AS rider,
           2097600::DECIMAL(18,2) AS fixed_store
),
margin AS (
    SELECT *,
           revenue - packaging - rider AS variable_cm,
           revenue - packaging - rider - fixed_store AS final_cm
    FROM reported
)
SELECT *,
       ROUND(variable_cm / NULLIF(orders,0), 2) AS variable_cm_per_order,
       ROUND(final_cm / NULLIF(orders,0), 2) AS cm_per_order,
       ROUND(100 * final_cm / NULLIF(revenue,0), 2) AS cm_pct
FROM margin;
```

</details>

**Output:** ₹1,345,906.95 variable contribution; −₹751,693.05 final modeled contribution; −₹25.62/order; −23.11% of modeled revenue.

**Explanation:** Night orders as a group recover their variable expenses, but not the fixed night-store burden. This is contribution margin, not full-company net profit.

**Validation:** ₹3,253,201.95 − ₹4,004,895.00 = −₹751,693.05. All per-order values are calculated from unrounded totals; the fixed cost per order rounds to ₹71.49 (the source report displayed ₹71.48).

### Q5. Night versus day

**Question:** How does the night order compare with a daytime order?

**Solution:** Use consistent delivered-order denominators, separate variable costs from night-specific fixed expenses, and compare variable contribution as the like-for-like operational measure.

<details>
<summary>Query — reconcile the previously reported daypart aggregates</summary>

```sql
WITH reported(daypart, orders, revenue, variable_cost, night_fixed) AS (
    VALUES
      ('Night', 29343, 3253201.95, 1907295.00, 2097600.00),
      ('Day', 144383, 19736432.55, 6048207.00, 0.00)
)
SELECT daypart, orders,
       ROUND(revenue / NULLIF(orders,0),2) AS revenue_per_order,
       ROUND((revenue-variable_cost)/NULLIF(orders,0),2) AS variable_cm_per_order,
       ROUND((revenue-variable_cost-night_fixed)/NULLIF(orders,0),2) AS modeled_cm_per_order,
       ROUND(100*(revenue-variable_cost-night_fixed)/NULLIF(revenue,0),2) AS modeled_cm_pct
FROM reported;
```

</details>

**Output**

| Metric | Night | Day |
|---|---:|---:|
| Delivered orders | 29,343 | 144,383 |
| Gross AOV (reported) | ₹475.08 | ₹575.30 |
| Modeled revenue/order | ₹110.87 | ₹136.69 |
| Average rider cost (reported) | ₹58.00 | ₹34.89 |
| Variable contribution/order | ₹45.87 | ₹94.80 |
| Night-specific fixed cost / order | ₹71.49 | Not included |
| Final modeled contribution / order | **−₹25.62** | **₹94.80** |
| Modeled contribution % | −23.11% | 69.36% |

**Explanation:** Night variable contribution is less than half the daytime benchmark. The night final CM also carries incremental night-store expenses; the daytime figure excludes daytime fixed costs.

**Validation:** Order counts match M1. Daytime revenue/cost aggregates are previously reported values, not independently regenerated. The day margin is not a fully loaded company margin.

### Q6. City profitability

**Question:** Which city has the most negative contribution per night order?

**Solution:** Aggregate revenue and variable costs by standardized city, then deduct all applicable store-night costs. Rank by CM/order rather than just total loss.

<details>
<summary>Query — rank and reconcile the reported city model</summary>

```sql
WITH reported(city, orders, final_cm) AS (
    VALUES
      ('Bengaluru', 10070, -56452.86),
      ('Mumbai', 8973, -119917.87),
      ('Hyderabad', 5061, -285900.42),
      ('Gurugram', 5239, -289421.90)
)
SELECT city, orders, final_cm,
       ROUND(final_cm / NULLIF(orders,0), 2) AS cm_per_order,
       RANK() OVER (ORDER BY final_cm / NULLIF(orders,0)) AS worst_rank
FROM reported
ORDER BY worst_rank;
```

See the [source-level SQL](#source-level-sql-for-final-validation) for the underlying costed city × hour aggregation.

</details>

**Output**

| City | Orders | Total CM (₹) | Loss/order (₹) | Loss/order magnitude |
|---|---:|---:|---:|---|
| Hyderabad | 5,061 | −285,900.42 | **−56.49** | ██████████ |
| Gurugram | 5,239 | −289,421.90 | −55.24 | █████████▊ |
| Mumbai | 8,973 | −119,917.87 | −13.36 | ██▍ |
| Bengaluru | 10,070 | −56,452.86 | −5.61 | █ |

*Bars show absolute loss per order on a common scale; exact signed values are in the previous column.*

**Explanation:** Hyderabad is worst per order, while Gurugram has the largest total loss in this consistent reported baseline. Equal assumed fixed costs of ₹524,400 per city amplify the losses in lower-demand cities.

**Validation:** City orders sum to 29,343 and city margins sum to −₹751,693.05. The reported 16 store-level losses are consistent with a broad city cost recovery issue; individual store and calendar results should be regenerated from source data. Other preliminary city tables from earlier investigation stages should not be mixed with this baseline.

### Q7. Hourly profitability

**Question:** Which night hours generate enough contribution to justify keeping them open?

**Solution:** Compare actual reported hourly order volume and variable contribution. For an illustrative full CM by hour, allocate the 4-hour store-night fixed cost equally across all four hours, including hours with no orders. This is an accounting allocation, not an estimate of avoidable cost.

<details>
<summary>Query — reconcile hourly results with an explicit fixed-cost allocation</summary>

```sql
WITH reported(hour_ist, orders, variable_cm) AS (
    VALUES
      ('00:00–01:00', 12281, 563982.64),
      ('01:00–02:00', 8796, 401326.60),
      ('02:00–03:00', 5303, 244826.20),
      ('03:00–04:00', 2963, 135771.51)
)
SELECT hour_ist, orders, variable_cm,
       ROUND(variable_cm / NULLIF(orders,0),2) AS variable_cm_per_order,
       2097600.00 / 4 AS allocated_fixed,
       variable_cm - 2097600.00 / 4 AS allocated_cm,
       ROUND((variable_cm - 2097600.00/4)/NULLIF(orders,0),2)
           AS allocated_cm_per_order
FROM reported
ORDER BY hour_ist;
```

</details>

**Output**

| Hour (IST) | Orders | Volume | Variable CM/order (₹) | Illustrative full CM/order (₹) |
|---|---:|---|---:|---:|
| 00:00–01:00 | 12,281 | ████████████ | 45.92 | +3.22 |
| 01:00–02:00 | 8,796 | █████████ | 45.63 | −13.99 |
| 02:00–03:00 | 5,303 | █████ | 46.17 | −52.72 |
| 03:00–04:00 | 2,963 | ███ | 45.82 | −131.16 |

*Volume bars share one scale. Full CM/order assumes ₹524,400 fixed cost allocated to each hour nationally. All four hours have positive variable contribution.*

**Explanation:** 71.83% of night demand occurs before 02:00 IST. Closing later hours only improves profit if the company avoids at least as much cost as the lost variable contribution. Do not assume a portion of a flat store-night charge automatically disappears.

**Validation:** Hourly volumes sum to 29,343; variable contribution sums to ₹1,345,906.95; illustrative fully allocated CM sums to −₹751,693.05. A source-level costed city × hour table is still needed to close the M2 rubric completely.

### Q8. Break-even and sensitivity

**Question:** How much improvement would make the night operating model viable?

**Solution:** Hold modeled variable contribution/order constant and compare required order volume or lower fixed expenses. Test simple sensitivity scenarios; these are not demand forecasts.

<details>
<summary>Query — break-even and sensitivity arithmetic</summary>

```sql
WITH base AS (
    SELECT 29343 AS orders, 1345906.95 AS variable_cm,
           2097600.00 AS fixed, 1701894.00 AS rider
)
SELECT CEIL(fixed / NULLIF(variable_cm/orders,0)) AS break_even_orders,
       ROUND(100 * (fixed / NULLIF(variable_cm,0) - 1),2)
           AS exact_implied_growth_pct,
       ROUND(100 * (fixed-variable_cm)/NULLIF(fixed,0),2)
           AS required_fixed_cost_reduction_pct
FROM base;

WITH base AS (
    SELECT 1345906.95 AS variable_cm, 2097600.00 AS fixed,
           1701894.00 AS rider
),
scenarios(name, demand_growth, fixed_reduction, rider_reduction) AS (
    VALUES
       ('Current',0.0,0.0,0.0),
       ('Fixed -10%',0.0,0.1,0.0),
       ('Fixed -20%',0.0,0.2,0.0),
       ('Fixed -30%',0.0,0.3,0.0),
       ('Rider -10%',0.0,0.0,0.1),
       ('Demand +20%',0.2,0.0,0.0),
       ('Combined +20% demand / -20% fixed',0.2,0.2,0.0)
)
SELECT name,
       ROUND((variable_cm+rider*rider_reduction)*(1+demand_growth)
             - fixed*(1-fixed_reduction),2) AS projected_cm
FROM base CROSS JOIN scenarios;
```

</details>

**Output**

| Break-even metric | Requirement |
|---|---:|
| Current orders | 29,343 |
| Break-even orders (rounded up) | 45,732 |
| Additional whole orders | 16,389 |
| Approximate pooled demand growth | 55.85% |
| Current orders/store-night | 32.17 |
| Required orders/store-night | 50.14 |
| Fixed expense reduction at current volume | 35.84% |

| Scenario | Projected contribution (₹) |
|---|---:|
| Current | −751,693.05 |
| Fixed cost −10% | −541,933.05 |
| Fixed cost −20% | −332,173.05 |
| Fixed cost −30% | −122,413.05 |
| Rider cost −10% | −581,503.65 |
| Orders +20% | −482,511.66 |
| Orders +20%, fixed costs −20% | −62,991.66 |

**Explanation:** Growth alone requires substantial additional demand under stable unit economics. Combined improvements nearly eliminate the modeled loss, but still do not attain break-even.

**Validation:** The scenario model uses the reconciled preliminary totals; it ignores changes in pricing, demand response, capacity, refunds, and incremental costs. This is a sensitivity exercise, not a prediction.

### Q9. Business recommendation

**Question:** What should Zippto do with the night-delivery model?

**Solution:** Retain the service selectively while validating truly avoidable costs, improving basket value and testing demand/cost improvements by city. Prioritize Hyderabad and Gurugram for review; run controlled improvements in Bengaluru and Mumbai.

**Query / evidence:** [City ranking](#q6-city-profitability), [hourly contribution](#q7-hourly-profitability), [break-even scenarios](#q8-break-even-and-sensitivity).

**Output:** The preliminary evidence supports the CFO's concern, but positive variable contribution means unconditional closure is not automatically the best decision.

**Explanation:** A store or hour should be removed only after comparing avoidable expense to lost contribution and customer impact. Growth and experiment conclusions belong in M4; the final management decision belongs in M6.

**Validation:** Reconfirm all costs and refund linkage, and evaluate the growth experiment before finalizing the CFO recommendation.

## Validation and exceptions

| Validation check | Status |
|---|---|
| M1 final delivered counts agree with reported night/day counts | Passed |
| Revenue bridge, total cost and final CM arithmetic | Passed |
| City and hourly totals reconcile to the modeled national total | Passed |
| Raw cost sheet and 22% revenue assumption | Pending source verification |
| Refund-to-delivered-order linkage and any fee/discount reversals | Pending source verification; earlier CFO report reported 0 unmatched but did not supply linkage SQL |
| Eligible store-night calendar, including zero-order nights | 912 modeled; verify from source |
| City × hour fully costed output | Pending source-level run; separate city and hour results are available |
| Financial model executable end-to-end | SQL below is a proposed final-validation template, not an executed source query |

Previously encountered exceptions: timezone text matching on imported TIMESTAMPTZ, duplicate order IDs, UNION ordering, and division by zero. The M1 canonical CTE fixes duplicate inflation and normalizes raw timestamps. Use explicit CTEs, qualified join keys and NULLIF for denominators; retain missing cost joins as validation failures rather than zero cost.

## Source-level SQL for final validation

<details>
<summary>Expand final validation input contract and city × hour SQL</summary>

Required inputs (names are **proposed logical views**, not assertions about existing table names):

| Input | Grain and required fields |
|---|---|
| `canonical_orders` | One row per M1 canonical order; fields `order_id, city, store_id, created_at_ist, status, gmv, discount, delivery_fee`. Materialize M1's canonical CTE into this view. |
| `refund_to_order` | One row per canonical refund ID, `refund_order_id, original_order_id`; use the verified dataset linkage rule and audit all unmatched or multi-mapped refunds. The actual linkage is not yet established. |
| `hourly_costs` | One row per hour, `hour_of_day, rider_cost_per_order`; map the verified columns from `cost_rider_by_hour.csv` (expand bands to 24 hours if necessary). |
| `store_night_calendar` | One row per eligible store/date, `store_id, city, night_date, fixed_cost`; construct all store-nights including zero-order dates from the verified schedule. |
| Rate assumptions | 22% goods revenue and ₹7 packaging are preliminary; replace from the source cost/brief before treating the result as final. |

**Prechecks:** The following must return no rows or zero exceptions before relying on the financial aggregation.

```sql
-- Duplicate cost or store-night keys and coverage
SELECT hour_of_day, COUNT(*) AS n
FROM hourly_costs GROUP BY hour_of_day HAVING COUNT(*) <> 1;

SELECT store_id, night_date, COUNT(*) AS n
FROM store_night_calendar
GROUP BY store_id, night_date HAVING COUNT(*) <> 1;

SELECT COUNT(*) AS invalid_cost_rows
FROM hourly_costs
WHERE hour_of_day IS NULL OR hour_of_day NOT BETWEEN 0 AND 23
   OR rider_cost_per_order IS NULL OR rider_cost_per_order < 0;

SELECT COUNT(*) AS costed_hours FROM hourly_costs; -- expect 24

SELECT COUNT(*) AS invalid_store_cost_rows
FROM store_night_calendar
WHERE store_id IS NULL OR city IS NULL OR night_date IS NULL
   OR fixed_cost IS NULL OR fixed_cost < 0;

-- Refund records must map once to existing delivered orders.
SELECT r.order_id, COUNT(m.refund_order_id) AS mappings
FROM canonical_orders r
LEFT JOIN refund_to_order m ON r.order_id = m.refund_order_id
WHERE r.status = 'REFUNDED'
GROUP BY r.order_id HAVING COUNT(m.refund_order_id) <> 1;

SELECT COUNT(*) AS invalid_refund_links
FROM refund_to_order m
LEFT JOIN canonical_orders r ON r.order_id = m.refund_order_id
LEFT JOIN canonical_orders d ON d.order_id = m.original_order_id
WHERE r.order_id IS NULL OR r.status <> 'REFUNDED'
   OR d.order_id IS NULL OR d.status <> 'DELIVERED';

SELECT COUNT(*) AS delivered_without_cost
FROM canonical_orders o
LEFT JOIN hourly_costs h
  ON EXTRACT(HOUR FROM o.created_at_ist) = h.hour_of_day
WHERE o.status = 'DELIVERED' AND o.created_at_ist >= TIMESTAMP '2026-09-28'
  AND h.hour_of_day IS NULL;

SELECT COUNT(*) AS night_orders_without_calendar
FROM canonical_orders o
LEFT JOIN store_night_calendar c
  ON o.store_id = c.store_id AND CAST(o.created_at_ist AS DATE) = c.night_date
WHERE o.status = 'DELIVERED' AND o.created_at_ist >= TIMESTAMP '2026-09-28'
  AND EXTRACT(HOUR FROM o.created_at_ist) < 4
  AND (c.store_id IS NULL OR c.city IS DISTINCT FROM o.city);
```

Once prechecks pass, run this read-only city × hour cost model. The fixed-cost allocation is equal across the four night hours, not a marginal cost assumption. Post-launch refunds are attributed to the original delivered order's hour/city; this model assumes refunds recorded by the observation end are included. Confirm the brief's refund cut-off and fee/discount reversal handling before execution.

```sql
WITH refund_totals AS (
    SELECT m.original_order_id, SUM(r.gmv) AS refund_gmv
    FROM refund_to_order m
    JOIN canonical_orders r ON r.order_id = m.refund_order_id
    WHERE r.status = 'REFUNDED'
      AND r.created_at_ist < TIMESTAMP '2026-11-24'
    GROUP BY m.original_order_id
),
order_financials AS (
    SELECT o.order_id, o.city, o.store_id,
           CAST(o.created_at_ist AS DATE) AS order_date,
           CAST(EXTRACT(HOUR FROM o.created_at_ist) AS INTEGER) AS hour_ist,
           o.gmv AS gross_gmv,
           COALESCE(r.refund_gmv,0) AS signed_refund_gmv,
           o.discount, o.delivery_fee,
           0.22 * (o.gmv + COALESCE(r.refund_gmv,0) - o.discount)
               + o.delivery_fee AS modeled_revenue,
           7.00 AS packaging, h.rider_cost_per_order AS rider
    FROM canonical_orders o
    LEFT JOIN refund_totals r ON r.original_order_id = o.order_id
    JOIN hourly_costs h
      ON EXTRACT(HOUR FROM o.created_at_ist) = h.hour_of_day
    WHERE o.status = 'DELIVERED'
      AND o.created_at_ist >= TIMESTAMP '2026-09-28'
      AND o.created_at_ist < TIMESTAMP '2026-11-24'
),
variable_by_hour AS (
    SELECT city, hour_ist, COUNT(*) AS orders,
           SUM(gross_gmv) AS gross_gmv,
           SUM(signed_refund_gmv) AS signed_refund_gmv,
           SUM(discount) AS discounts, SUM(delivery_fee) AS delivery_fees,
           SUM(modeled_revenue) AS revenue, SUM(packaging) AS packaging,
           SUM(rider) AS rider,
           SUM(modeled_revenue-packaging-rider) AS variable_cm
    FROM order_financials GROUP BY city, hour_ist
),
fixed_by_hour AS (
    SELECT c.city, h.hour_ist, SUM(c.fixed_cost/4.0) AS fixed_store
    FROM store_night_calendar c
    CROSS JOIN range(0,4) AS h(hour_ist)
    WHERE c.night_date BETWEEN DATE '2026-09-28' AND DATE '2026-11-23'
    GROUP BY c.city, h.hour_ist
),
joined AS (
    SELECT COALESCE(v.city,f.city) AS city,
           COALESCE(v.hour_ist,f.hour_ist) AS hour_ist,
           COALESCE(v.orders,0) AS orders,
           COALESCE(v.gross_gmv,0) AS gross_gmv,
           COALESCE(v.signed_refund_gmv,0) AS signed_refund_gmv,
           COALESCE(v.discounts,0) AS discounts,
           COALESCE(v.delivery_fees,0) AS delivery_fees,
           COALESCE(v.revenue,0) AS revenue,
           COALESCE(v.packaging,0) AS packaging,
           COALESCE(v.rider,0) AS rider,
           COALESCE(v.variable_cm,0) AS variable_cm,
           COALESCE(f.fixed_store,0) AS fixed_store
    FROM variable_by_hour v
    FULL OUTER JOIN fixed_by_hour f
      ON v.city = f.city AND v.hour_ist = f.hour_ist
)
SELECT city, hour_ist,
       CASE WHEN hour_ist < 4 THEN 'Night' ELSE 'Day' END AS daypart,
       orders, gross_gmv, signed_refund_gmv,
       gross_gmv + signed_refund_gmv AS adjusted_gmv,
       discounts, delivery_fees, revenue, rider, packaging,
       fixed_store, variable_cm,
       variable_cm - fixed_store AS final_cm,
       ROUND((variable_cm-fixed_store)/NULLIF(orders,0),2) AS cm_per_order,
       ROUND(100*(variable_cm-fixed_store)/NULLIF(revenue,0),2) AS cm_pct
FROM joined
ORDER BY city, hour_ist;
```

For day/night or city summaries, aggregate the CITY × HOUR numerators, costs and order counts first and then divide. Never average subgroup margin percentages. Keep zero-order cost rows when aggregating.

</details>

## Reproduce the executive image

<details>
<summary>Python / Matplotlib code (uses reported M2 totals)</summary>

Save as a Python script and run with Matplotlib installed. Adjust the baseline constants after final validation. This creates the agreed 16:9 PNG; no misleading LTV:CAC or CAC payback metrics are included because acquisition and lifetime-value inputs are unavailable.


```python
from decimal import Decimal as D
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
from pathlib import Path

OUT = Path('M2_Executive_Summary.png')
n = D(29343)
revenue = D('3253201.95')
packaging = D(205401)
rider = D(1701894)
fixed = D(2097600)
cm = revenue - packaging - rider - fixed
vals = [float(x/n) for x in [revenue, -packaging, -rider, -fixed, cm]]
pcts = [float(x/revenue*100) for x in [revenue,-packaging,-rider,-fixed,cm]]
starts = [0, vals[0], vals[0]+vals[1], vals[0]+vals[1]+vals[2], 0]
ends = [vals[0], starts[1]+vals[1], starts[2]+vals[2], starts[3]+vals[3], vals[4]]

ink='#0F172A'; muted='#475569'; slate='#94A3B8'; line='#E2E8F0'; red='#EF4444'
plt.rcParams.update({'font.family':'DejaVu Sans','text.color':ink,'axes.facecolor':'white','figure.facecolor':'white','axes.edgecolor':line,'axes.unicode_minus':True})
fig=plt.figure(figsize=(16,9),dpi=200,facecolor='white')
# Header
fig.text(.065,.924,'ZIPPTO  /  NIGHT OWL',fontsize=13,fontweight='bold',color=muted)
fig.text(.065,.867,'Night delivery is margin-negative',fontsize=34,fontweight='bold',color=ink)
fig.text(.065,.818,'Unit economics  •  28 Sep–23 Nov 2026  •  29,343 delivered night orders  •  4 cities',fontsize=15,color=muted)
fig.text(.935,.924,'M2  /  PRELIMINARY',fontsize=12,fontweight='medium',color=muted,ha='right')
# Three KPI strip
kpis=[('CONTRIBUTION / ORDER','−₹25.62'),('CONTRIBUTION MARGIN','−23.11%'),('TOTAL CONTRIBUTION','−₹7.52L')]
for x,(label,value) in zip([.065,.378,.69],kpis):
    fig.text(x,.748,label,fontsize=12,color=muted,fontweight='medium')
    fig.text(x,.681,value,fontsize=34,fontweight='bold',color=ink)
for x in [.352,.664]:
    fig.add_artist(plt.Line2D([x,x],[.665,.775],transform=fig.transFigure,color=line,lw=1))
fig.add_artist(plt.Line2D([.065,.935],[.63,.63],transform=fig.transFigure,color=line,lw=1))
# Main waterfall
fig.text(.065,.587,'Contribution bridge',fontsize=20,fontweight='bold')
fig.text(.065,.552,'₹ per delivered night order  |  % of net revenue',fontsize=12,color=muted)
ax=fig.add_axes([.078,.245,.844,.286])
xs=np.arange(5); width=.52
for i,(a,b) in enumerate(zip(starts,ends)):
    ax.bar(xs[i],abs(b-a),bottom=min(a,b),width=width,color=red if i==4 else slate,zorder=3)
for i in range(3):
    ax.plot([xs[i]+width/2,xs[i+1]-width/2],[ends[i],ends[i]],color=slate,lw=1.25,ls=(0,(3,3)),zorder=2)
# Connector at final negative level not necessary (final is anchored at zero).
ax.axhline(0,color='#64748B',ls=(0,(4,5)),lw=1,zorder=1)
ax.text(4.57,0,'₹0',ha='left',va='center',fontsize=11,color=muted)
for i,(a,b,val,pct) in enumerate(zip(starts,ends,vals,pcts)):
    sign='−' if val<0 else ''
    # Negative terminal label below the bar; other labels just above the upper edge.
    top=max(a,b); bottom=min(a,b)
    ax.text(i, bottom-5 if i==4 else top+5, f'{sign}₹{abs(val):,.2f}  ({pct:+.1f}%)' if i not in [0] else f'₹{val:,.2f}  (100%)',
            ha='center',va='top' if i==4 else 'bottom',fontsize=14,color=red if i==4 else ink,fontweight='medium',clip_on=False)
ax.set_xticks(xs,['Net revenue','Packaging','Rider','Night store','Final CM'],fontsize=14,color=ink)
ax.tick_params(axis='x',length=0,pad=13)
ax.set_xlim(-.55,4.73); ax.set_ylim(-48,143)
ax.set_yticks([])
for spine in ax.spines.values():spine.set_visible(False)
# Conclusion, evidence & scope
fig.add_artist(plt.Line2D([.065,.935],[.181,.181],transform=fig.transFigure,color=line,lw=1))
fig.text(.065,.137,'KEY FINDING',fontsize=12,fontweight='bold',color=muted)
fig.text(.205,.137,'₹45.87 variable contribution/order is outweighed by ₹71.49 of modeled store cost/order.',fontsize=14,fontweight='medium')
fig.text(.065,.090,'Sources: orders.csv • stores.csv • cost_rider_by_hour.csv • CFO investigation outputs (reported)',fontsize=11,color=muted)
fig.text(.065,.058,'Assumptions: 16 stores × 57 nights × ₹2,300/store-night. Cost rates and refund linkage await final verification.',fontsize=11,color=muted)
fig.savefig(OUT,dpi=200,facecolor='white')
plt.close(fig)
print(OUT)
```

</details>

## Source and placement notes

- Evidence: M1 final master validation (23 December 2026); CFO investigation report, particularly financial model and city/hour results; previously reported daypart aggregates. The CFO report's rounded headline numbers are recomputed from its unrounded totals here.
- Dataset files expected: `orders.csv`, `stores.csv`, `cost_rider_by_hour.csv`, and original cost instructions. Refund linkage and cost schema must be confirmed from the dataset rather than inferred.
- Repository placement: save this document under `docs/` and the executive PNG under `assets/`; the relative image path and M1/README links then work. Update the main README with the link to this document and the image.

---

[↑ Back to executive summary](#executive-summary) · [← Project overview](../README.md)
