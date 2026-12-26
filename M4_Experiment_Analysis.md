[← Project overview](../README.md) · [M1 Data Quality](M1_Data_Quality.md) · [M2 Unit Economics](M2_Unit_Economics.md) · [M3 Business Questions](M3_Business_Questions.md)

# M4 — Free Delivery Experiment Analysis

**Zippto Night Owl · India AI Open 2026 · Data Analyst (Gen AI)**

**Business question:** Does waiving the midnight delivery fee increase demand enough to justify the cost?

## Experiment at a glance

> **Verdict: Do not scale blanket free night delivery on this evidence.** The free-delivery group made more night orders, but there was no statistically established overall conversion or basket-size increase, and modeled variable contribution/user was lower. The frequency advantage largely disappeared by week 8.

| Order frequency | Variable CM / assigned user (before refunds) | Weekly frequency lift |
|:---:|:---:|:---:|
| **+14.85%** | **−30.96%** | **+36.57% → −0.03%** |
| 0.6501 → 0.7467 orders/user | ₹40.30 → ₹27.82 | Week 1 → Week 8 |
| p = 1.65e−10 | p = 4.31e−48; modeled | Decline test p = 2.32e−14 |

**Experiment sample:** 42,000 assigned users · 20,902 control · 21,098 free delivery · 29,343 delivered night orders. Control paid ₹25 per night order; treatment paid ₹0.

| Investigation | Answer in one line | Jump to evidence |
|---|---|---|
| Allocation and validity | No sample-ratio mismatch; one small baseline activity imbalance | [M4.01](#m401--randomisation-and-baseline-balance) |
| Conversion | +0.35 percentage points; not significant | [M4.02](#m402--conversion) |
| Frequency and repeat | +14.85% orders/user; +1.34 pp assigned-user repeat | [M4.03](#m403--frequency-and-repeat) |
| Average order value | +₹0.99; not significant | [M4.04](#m404--average-order-value) |
| Marginal economics | −₹12.48 variable contribution per assigned user, before refunds | [M4.05](#m405--contribution-margin) |
| Novelty effect | Early advantage declines; significant early-to-late contrast | [M4.06](#m406--weekly-novelty-effect) |
| Daytime spillover | +0.0326 orders/user; not significant | [M4.07](#m407--daytime-spillover) |

[Statistical method](#statistical-method) · [Decision and limitations](#decision-and-limitations) · [Master SQL](#master-query) · [Complete executed output](#complete-query-output)

**Evidence status:** User-executed DuckDB master query (23 Dec 2026), with all 103 returned rows embedded below. Demand, allocation, AOV and weekly results are observed query outputs. The finance model is conditional on the stated commission/packaging assumptions and refund attribution; the assignment timestamp has not yet been validated. No fresh database execution was performed while writing this report.

**Scope:** Eight full weeks, 28 Sep–22 Nov 2026 (IST); the query additionally includes 23 Nov boundary observations through 23 Nov 05:03:47 IST. Zero delivered night orders fall on that partial ninth week. Baseline: 3 Aug–27 Sep (first day begins at the earliest available observation). Night = 00:00 inclusive to 04:00 exclusive. Cleaned delivered orders; experiment analysis uses all assigned users, including zero-order users.

---

## M4.01 — Randomisation and baseline balance

**Question:** Is the allocation consistent with a 50:50 randomised experiment, with comparable baseline behaviour?

**Solution:** Check sample-ratio mismatch (SRM), assignment uniqueness, pre-launch activity and geographic distribution; use actual assignment rather than whether a customer received a fee waiver.

| Check | Result |
|---|---:|
| Assigned customers | 42,000 |
| Control | 20,902 (49.77%) |
| Free delivery | 21,098 (50.23%) |
| Duplicate assignment rows | 0 |
| Conflicting assignment IDs | 0 |
| Missing IDs / unknown group labels | 0 / 0 |
| Unassigned delivered night orders | 0 |
| Canonical records after M1 | 335,647 |
| SRM Pearson χ² (1 df) | 0.914667 |
| SRM p-value | 0.3389 |

```text
Control        ████████████████████ 49.77%
Free delivery  ████████████████████ 50.23%
```

**Allocation conclusion:** No statistically detected departure from the expected 50:50 allocation (p > 0.05). This is not proof that randomisation is flawless.

### Baseline comparability

| Pre-launch metric | Control | Free delivery | Difference (T−C) | 95% CI | p-value |
|---|---:|---:|---:|---:|---:|
| Any delivered order (%) | 85.767 | 86.819 | 1.052 | [0.394, 1.710] | 0.0017 |
| Delivered orders / assigned user | 3.414 | 3.408 | -0.007 | [-0.065, 0.052] | 0.8257 |
| GMV / assigned user (INR) | 1,972.911 | 1,961.779 | -11.131 | [-46.187, 23.925] | 0.5337 |
| Dominant city: Bengaluru (%) | 28.949 | 29.894 | 0.944 | [0.073, 1.816] | 0.0337 |
| Dominant city: Gurugram (%) | 15.630 | 15.324 | -0.306 | [-0.998, 0.385] | 0.3854 |
| Dominant city: Hyderabad (%) | 15.434 | 15.257 | -0.177 | [-0.866, 0.513] | 0.6157 |
| Dominant city: Mumbai (%) | 25.754 | 26.344 | 0.590 | [-0.249, 1.430] | 0.1682 |
| Dominant city: No pre-launch city (%) | 14.233 | 13.181 | -1.052 | [-1.710, -0.394] | 0.0017 |

**Explanation:** Pre-launch order frequency and GMV/user are similar. The treatment group has a slightly higher probability of a pre-launch purchase (86.82% vs 85.77%, +1.05 pp, p = 0.0017; standardised difference ≈ 0.031). Bengaluru's dominant-city share also differs in an unadjusted test (p = 0.0337), while the no-city indicator mirrors the pre-purchase difference. These are small imbalances, not independent proof of broken randomisation; several balance tests were conducted. A baseline-adjusted sensitivity analysis would help establish robustness.

**Query:** [Master SQL](#master-query) → `assignment_raw`, `assignment_ids`, `allocation_test`, `pre_dominant_city`, `metric_points`.

**Validation:** All 29,343 night orders match valid experiment assignments and groups total 42,000; no duplicate or invalid assignment IDs. Check the actual `assigned_at` timestamps before making an unqualified causal claim (see [remaining checks](#remaining-validation)).

[↑ Back to overview](#experiment-at-a-glance)

---

## M4.02 — Conversion

**Question:** Did free delivery persuade more assigned users to place at least one delivered night order?

**Answer:** Not statistically demonstrated during the full observation period.

| Metric | Control | Free delivery |
|---|---:|---:|
| Assigned users | 20,902 | 21,098 |
| Users with ≥1 night order | 4,426 | 4,542 |
| Conversion | 21.175% | 21.528% |

**Effect:** +0.353 pp (relative +1.67%); 95% CI [−0.431, +1.137] pp; p = 0.3773.

```text
Control        ████████████████████ 21.175%
Free delivery  ████████████████████ 21.528%
```

**Query:** [Master SQL](#master-query) → `user_period`, `metric_points` (Night conversion), `effect_results`.

**Explanation:** Conversion = assigned customers with ≥1 delivered night order ÷ all assigned customers. The confidence interval includes zero. No significant conversion difference is not proof of identical conversion.

**Validation:** 4,426 + 4,542 = 8,968 night customers, matching the prior repeat analysis. The denominator is not restricted to purchasers.

[↑ Back to overview](#experiment-at-a-glance)

---

## M4.03 — Frequency and repeat

**Question:** Did the waived delivery fee increase night purchases and repeat behaviour?

**Answer:** Yes, order frequency and the assigned-user repeat probability were higher in the treatment group.

| Metric | Control | Free delivery | Treatment effect |
|---|---:|---:|---:|
| Delivered night orders | 13,589 | 15,754 | +2,165 raw orders* |
| Night orders per assigned user | 0.650129 | 0.746706 | +0.096577 |
| Relative frequency lift | — | — | **+14.85%** |
| Repeat customers (≥2 night orders) | 3,685 | 4,002 | +317 raw customers* |
| Repeat probability among all assigned users | 17.630% | 18.969% | +1.339 pp |

*Raw counts differ partly because group sizes differ. Compare rates to evaluate the experiment.*

```text
Night orders / assigned user
Control        █████████████████     0.6501
Free delivery  ████████████████████  0.7467
```

| Metric | Difference (T−C) | 95% CI | p-value |
|---|---:|---:|---:|
| Night orders/user | 0.096577 | [0.066961, 0.126192] | 1.65e−10 |
| Repeat among assigned (%) | 1.338731 pp | [0.599288, 2.078173] pp | 0.000388 |
| Repeat among night purchasers (%) | 4.852944 pp | [3.405223, 6.300664] pp | 5.06e−11 |

**Query:** [Master SQL](#master-query) → `user_period`, `metric_points` (frequency, repeat), `group_stats`, `effects`.

**Explanation:** Every assigned user, even one with zero orders, remains in the denominator (intention-to-treat). The measured effect is about 9.66 extra night orders per 100 assigned users during the experiment. Repeat among purchasers was 83.26% versus 88.11%, but that conditional comparison selects on post-assignment behaviour and is not itself a clean causal effect. The assigned-user repeat metric is the stronger experimental measure.

**Validation:** 13,589 + 15,754 = 29,343 (M1); 3,685 + 4,002 = 7,687 repeat customers, or 85.72% of 8,968 night buyers (M3 Q8). The unrounded relative lift is 14.8549978%, consistent with M3 Q12 (14.85% at two decimals).

[↑ Back to overview](#experiment-at-a-glance)

---

## M4.04 — Average order value

**Question:** Did free delivery increase the value of each night basket?

**Answer:** No statistically established increase.

| Metric | Control | Free delivery |
|---|---:|---:|
| Delivered night GMV | ₹64,48,561.05 | ₹74,91,593.21 |
| Delivered night orders | 13,589 | 15,754 |
| Gross AOV | ₹474.54 | ₹475.54 |

**Effect:** +₹0.99 (relative +0.21%); 95% CI [−₹4.21, +₹6.19]; p = 0.7081.

```text
Control        ████████████████████ ₹474.54
Free delivery  ████████████████████ ₹475.54
```

**Query:** [Master SQL](#master-query) → `metric_points` (Night AOV), `group_stats`, `group_se`.

**Explanation:** AOV is a ratio of total delivered gross GMV to total delivered orders, not the mean of customer-level AOVs. Confidence intervals account for multiple orders from the same assigned customer. The treatment can change which orders occur, so an AOV contrast describes the realized order mix; it does not identify a pure basket-size effect on identical buyers.

**Validation:** Group gross GMV sums to ₹1,39,40,154.26 and implies a national night AOV of ₹475.08, matching the M2 gross baseline. Gross GMV per assigned user nevertheless rises by ₹46.57 (+15.10%; 95% CI [₹32.03, ₹61.11], p = 3.45e−10), driven primarily by frequency, not basket value.

[↑ Back to overview](#experiment-at-a-glance)

---

## M4.05 — Contribution margin

**Question:** Do the additional orders cover the lost delivery-fee revenue and variable operating costs?

**Answer:** The preliminary before-refund variable contribution is lower for the free-delivery group, both per assigned user and per delivered night order.

| Financial measure | Control | Free delivery | Difference per comparable unit |
|---|---:|---:|---:|
| Actual delivery fee/order | ₹25.00 | ₹0.00 | −₹25.00 |
| Total delivery fees | ₹3,39,725 | ₹0 | — |
| Modeled variable contribution (before refunds) | ₹8,42,317.99 | ₹5,86,968.58 | — |
| Variable CM / delivered order | ₹61.99 | ₹37.26 | −₹24.73 |
| Variable CM / assigned user | ₹40.30 | ₹27.82 | **−₹12.48** |
| Signed refund GMV by refund-row night timestamp (proxy) | −₹2,58,147.26 | −₹2,58,965.26 | — |
| Variable CM/user — refund timestamp proxy | ₹37.58 | ₹25.12 | −₹12.46 |

```text
Variable CM / assigned user (before refunds)
Control        ████████████████████ ₹40.30
Free delivery  ██████████████       ₹27.82
```

| Financial effect | Difference (T−C) | 95% CI | p-value |
|---|---:|---:|---:|
| Before-refund variable CM / user | −₹12.48 | [−₹14.16, −₹10.80] | 4.31e−48 |
| Before-refund variable CM / order | −₹24.73 | [−₹25.87, −₹23.59] | <1e−300* |
| Refund timestamp proxy variable CM / user | −₹12.46 | [−₹14.17, −₹10.75] | 2.73e−46 |

*The before-refund per-order p-value was returned as 0 due to numerical underflow, not a literal zero probability. Use its effect size and confidence interval; the tail approximation is not a precise estimate of extreme p-values.*

**Query:** [Master SQL](#master-query) → `params`, `eligible_orders`, `user_activity`, `user_period`, `metric_points` (CM metrics).

**Model:**

```text
Modeled variable CM before refunds
= 0.22 × (delivered GMV − discount)
  + delivery fee − ₹7 packaging − ₹58 night rider

Refund-timestamp sensitivity
= before-refund variable CM + 0.22 × signed refund GMV
```

**Explanation:** The model estimates the incremental financial effect of a price incentive at a shared store-night schedule. Compare contribution per assigned user, not just per order, to capture the additional orders and lost fee revenue together. Shared night-store costs are excluded from the marginal comparison; they still belong in the fully loaded M2 P&L. If treatment changes staffing or capacity, those incremental costs must be included. The experiment estimates the incremental fee policy, not the entire night operation versus no night operation.

**Validation and financial caveats:**

- All 24 cost-sheet rows were returned; night hours 0, 1, 2 and 3 each have ₹58 rider cost. The ₹7 packaging and 22% revenue-rate assumptions need the original cost instructions verified; discount/revenue treatment must match them.
- Fee compliance is exact among observed night deliveries: 0% control orders and 100% treatment orders had zero delivery fees. This deterministic check does not require a p-value.
- Combined before-refund contribution = ₹14,29,286.57. It reconciles to M2's preliminary ₹13,45,906.95 after adding back 22% of M2's ₹3,78,998.28 refund magnitude.
- **Refund exception:** This run sums ₹5,17,112.52 in negative refund-row GMV based on the refund row's own night timestamp, versus ₹3,78,998.28 in the earlier M2 linked-order baseline. The definitions differ by ₹1,38,114.24; do not substitute the timestamp proxy for the brief's original-order refund assignment. It is useful as a sensitivity check only. Exact refund linkage, discounts and fee reversal rules remain open.
- Model results suggest a substantial contribution loss under free delivery, but final monetary conclusions remain conditional on the source cost model and matched refund treatment.

[↑ Back to overview](#experiment-at-a-glance)

---

## M4.06 — Weekly novelty effect

**Question:** Did the free-delivery benefit persist or fade?

**Answer:** The frequency advantage was strong at launch and fell to approximately zero in week 8. The early-to-late contrast provides statistical evidence of a decline; its retrospective choice makes it exploratory rather than a pre-registered test.

| Week (IST) | Control orders | Free delivery orders | Orders/user C | Orders/user T | Relative lift | 95% CI for absolute effect | p-value |
|---|---:|---:|---:|---:|---:|---:|---:|
| 1: 28 Sep–04 Oct | 1,659 | 2,287 | 0.0794 | 0.1084 | +36.57% | [0.022237, 0.035820] | 5.50e-17 |
| 2: 05 Oct–11 Oct | 1,649 | 2,117 | 0.0789 | 0.1003 | +27.19% | [0.014909, 0.027989] | 1.30e-10 |
| 3: 12 Oct–18 Oct | 1,779 | 2,012 | 0.0851 | 0.0954 | +12.05% | [0.003652, 0.016854] | 0.0023 |
| 4: 19 Oct–25 Oct | 1,652 | 1,908 | 0.0790 | 0.0904 | +14.42% | [0.005114, 0.017685] | 3.79e-04 |
| 5: 26 Oct–01 Nov | 1,675 | 1,863 | 0.0801 | 0.0883 | +10.19% | [0.001854, 0.014479] | 0.0112 |
| 6: 02 Nov–08 Nov | 1,703 | 1,934 | 0.0815 | 0.0917 | +12.51% | [0.003811, 0.016573] | 0.0017 |
| 7: 09 Nov–15 Nov | 1,711 | 1,856 | 0.0819 | 0.0880 | +7.47% | [-0.000305, 0.012530] | 0.0619 |
| 8: 16 Nov–22 Nov | 1,761 | 1,777 | 0.0843 | 0.0842 | -0.03% | [-0.006317, 0.006268] | 0.9940 |

### Frequency lift by week — free delivery vs control

```text

W1  ████████████████████████ +36.57%
W2  ██████████████████       +27.19%
W3  ████████                 +12.05%
W4  █████████                +14.42%
W5  ███████                  +10.19%
W6  ████████                 +12.51%
W7  █████                    +7.47%
W8  ·                        -0.03%

```

Bars represent relative lift at a common 0–36.57% positive scale. The dot marks week 8's negligible negative result; no ninth-week bar because that window contains no delivered night orders.

### Statistical test of novelty

Compare the mean weekly night orders/user in weeks 7–8 minus weeks 1–2, calculated within each customer. Then compare that change between experiment groups.

| Metric | Result |
|---|---:|
| Control: late − early | +0.003923 orders/user/week |
| Free delivery: late − early | −0.018272 orders/user/week |
| Difference in changes (T−C) | **−0.022195** |
| 95% CI | [−0.027894, −0.016496] |
| p-value | 2.32e−14 |

**Query:** [Master SQL](#master-query) → `periods`, `user_period`, `novelty_user`, `metric_points` (novelty significance).

**Explanation:** Relative lift drops from +36.57% at launch to −0.03% in week 8. The treatment's early-to-late advantage fell by about 2.22 weekly night orders per 100 assigned users relative to control. The evidence is consistent with a novelty effect, but does not establish the mechanism (other time-varying effects are possible). Week 8's p = 0.994 is not proof of equivalence.

**Validation:** Weekly orders sum to the overall 29,343. Week 9 is a partial observation window with zero delivered night orders, so it is excluded from the novelty comparison. The raw query displays degenerate zero estimates/CI for some week-9 metrics; these are not informative tests. The same assigned customers are used in the early/late contrast so repeated weeks are not treated as independent users.

[↑ Back to overview](#experiment-at-a-glance)

---

## M4.07 — Daytime spillover

**Question:** Does the promotional night offer also increase daytime orders?

| Metric | Control | Free delivery |
|---|---:|---:|
| Day delivered orders | 71,512 | 72,871 |
| Day orders per assigned user | 3.421299 | 3.453929 |

**Effect:** +0.032630 orders/user (+0.95%); 95% CI [−0.025976, +0.091236]; p = 0.2752.

**Query:** [Master SQL](#master-query) → `user_period`, `metric_points` (Day orders / assigned user).

**Explanation:** There is insufficient evidence of incremental daytime engagement from the randomized free night delivery offer. This does not answer a different observational question about daytime orders among selected night users.

**Validation:** 71,512 + 72,871 = 144,383 day orders; day + night = 173,726 delivered since launch (M1).

[↑ Back to overview](#experiment-at-a-glance)

---

## Statistical method

- **Randomisation:** Pearson SRM χ² test, 1 df, expected 50:50. Baseline checks examine activity, GMV and dominant pre-launch city (with a no-prior-city category).
- **Unit of analysis:** One assigned customer. Zero-order users are retained in all ITT outcomes; distinct buyer/conditional metrics have their own denominators.
- **Difference:** Treatment minus control. Relative lift = (treatment/control − 1) × 100 when the control value is positive. Binary outcomes expressed in % have absolute effects in percentage points.
- **Inference:** For a group ratio r = sum(X)/sum(Y), calculate Var(X−rY)/(n × mean(Y)²) using sample variance and covariance across customers. For means, Y=1. The independent-group difference standard error is √(Var(r_T)+Var(r_C)); 95% CI = difference ± 1.959964 × SE. A two-sided large-sample normal approximation gives p-values. This clusters each person's orders in a single statistical observation.
- **Novelty:** Early vs late change within each user, followed by a between-group comparison, rather than treating weeks from the same user as independent.
- **Interpretation:** Unadjusted 95% intervals and p-values; frequency is the central business outcome and conversion, AOV, margin, repeat, weekly and balance tests are additional analyses. Multiple comparisons and retrospective choice of novelty windows warrant caution. Very small p-values are approximate; practical significance matters beyond p < .05. Degenerate/no-exposure comparisons are descriptive, not informative tests.

## Decision and limitations

**Recommendation:** Do not scale the blanket free-delivery offer without a revised economic model. Consider a controlled minimum-basket threshold or targeted subsidy experiment, with contribution per assigned user as a guardrail and enough duration to evaluate sustained frequency. This is a policy recommendation under the preliminary financial model, not a claim that night delivery itself should close.

**Evidence:**

1. Frequency +14.85%, but full-period conversion +0.35 pp and AOV +₹0.99 are not significant.
2. Modeled before-refund contribution/user falls by ₹12.48 (−30.96%); refund timestamp sensitivity indicates a similar direction.
3. The incremental frequency advantage declines materially by week 8.

**Risks:** The test may have baseline imbalance; confirm assignment-time eligibility and analyze baseline-adjusted effects. Shared store staffing, congestion/interference, exact refund assignment, customer lifetime value beyond eight weeks and long-term behaviour are not settled by this analysis.

## Remaining validation

- [x] Assignment counts, duplicate keys and group labels.
- [x] M1 delivered order reconciliation and observed fee compliance.
- [x] Conversion, frequency, AOV, repeat and weekly inferential outputs.
- [x] Night rider cost verified from all four source hours.
- [ ] Confirm assignment dates precede exposure for all users; see supplementary query below.
- [ ] Test sensitivity to the pre-launch purchase imbalance (baseline-stratified/adjusted estimates).
- [ ] Verify packaging/commission and signed refund-to-original-order linkage; rerun margin with final M2 economic rules.
- [ ] If store-night capacity changes with treatment, incorporate associated incremental fixed costs.

<details>
<summary>Supplementary assignment-time audit — not yet executed</summary>

Run this with the original assignment CSV. The timestamp normalization follows M1; note that a timezone-naive assignment string is interpreted as IST here and must match the source documentation.

```sql
WITH a AS (
    SELECT customer_id, experiment_group, assigned_at,
           CASE WHEN regexp_matches(trim(assigned_at),'(Z|[+-][0-9]{2}:?[0-9]{2})$')
                THEN try_cast(assigned_at AS TIMESTAMPTZ) AT TIME ZONE 'Asia/Kolkata'
                ELSE try_cast(assigned_at AS TIMESTAMP)
           END AS assigned_at_ist
    FROM read_csv_auto('experiment_assignment.csv', all_varchar=true)
)
SELECT experiment_group,
       count(*) AS assigned_users,
       min(assigned_at_ist) AS first_assignment_ist,
       max(assigned_at_ist) AS last_assignment_ist,
       count(*) FILTER (WHERE assigned_at_ist IS NULL) AS invalid_timestamps,
       count(*) FILTER (WHERE assigned_at_ist > TIMESTAMP '2026-09-28 00:00:00') AS assigned_after_launch
FROM a
GROUP BY experiment_group
ORDER BY experiment_group;
```

If assignments occur after launch, count only post-assignment outcomes and use equivalent exposure time or assignment cohorts. Also verify the original timezone convention; do not infer it solely from parsed datetimes.

</details>

[↑ Back to overview](#experiment-at-a-glance)

---

## Master query

<details>
<summary>Expand exact DuckDB master SQL that produced the supplied results</summary>

This is the executed master query, retained verbatim for reproducibility. Its SQL comments define the provisional finance model and refund limitation; the report above interprets the verified rider-cost output and flags remaining checks. Place the supplied CSV files in the working directory, then execute this single read-only statement.

```sql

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

```

</details>

[↑ Back to overview](#experiment-at-a-glance)

## Complete query output

<details>
<summary>Expand all 103 output rows (TSV, as returned)</summary>

The following is the original supplied result, including the audit, baseline, full-period experiment, all weekly metrics and novelty test. The full output is preserved rather than rounded or silently altered.

```text

section	period	metric	control	free_delivery	difference	relative_lift_pct	ci95_low	ci95_high	p_value	n_control	n_free_delivery	test_result	detail
01 Data/randomization checks	all	50:50 SRM (assigned user counts)	20902	21098	196	NULL	NULL	NULL	0.3388792157729497	20902	21098	NO SRM DETECTED	Chi-square (1 df)=0.914667; expect p >= .05 (does not prove randomization)
01 Data/randomization checks	all	Assignment CSV column names	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	[customer_id, experiment_group, assigned_at]
01 Data/randomization checks	all	Assignment excess rows	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	0
01 Data/randomization checks	all	Canonical delivered invalid finances	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	0
01 Data/randomization checks	all	Canonical missing timestamp	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	0
01 Data/randomization checks	all	Canonical rows	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	335647
01 Data/randomization checks	all	Conflicting assignment IDs	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	0
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"9","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"5","rider_cost_per_order":"42.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"7","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"8","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"2","rider_cost_per_order":"58.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"10","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"11","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"12","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"13","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"14","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"0","rider_cost_per_order":"58.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"16","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"17","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"1","rider_cost_per_order":"58.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"19","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"20","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"21","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"22","rider_cost_per_order":"42.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"23","rider_cost_per_order":"42.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"18","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"4","rider_cost_per_order":"42.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"15","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"3","rider_cost_per_order":"58.0"}
01 Data/randomization checks	all	Cost sheet source row	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	{"hour":"6","rider_cost_per_order":"34.0"}
01 Data/randomization checks	all	Finance model	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	PRELIMINARY: 22% of GMV after discount + fee - Rs 7 packaging - Rs 58 night rider; shared fixed costs excluded
01 Data/randomization checks	all	Invalid assignment IDs excluded	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	0
01 Data/randomization checks	all	Last observed IST timestamp	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	2026-11-23 05:03:47
01 Data/randomization checks	all	Missing assignment ID	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	0
01 Data/randomization checks	all	Post-launch delivered night orders (all customers)	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	29343
01 Data/randomization checks	all	Post-launch delivered night orders without valid assignment	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	0
01 Data/randomization checks	all	Raw assignment label: control	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	20902
01 Data/randomization checks	all	Raw assignment label: free_delivery	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	21098
01 Data/randomization checks	all	Raw assignment rows	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	42000
01 Data/randomization checks	all	Refund model	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	PROXY ONLY: customer + refund-row IST timestamp; original order link and fee/discount reversals not verified
01 Data/randomization checks	all	Unknown or missing group label	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	0
01 Data/randomization checks	all	Unresolved business-conflict IDs	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	0
01 Data/randomization checks	all	Week 09 boundary rows (delivered night)	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NULL	NOT TESTED	0
02 Baseline balance	pre_launch	Any delivered order (%)	85.766912	86.818656	1.051744	1.226281	0.393916	1.709571	0.0017268067030109724	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=1792700.0/20902.0; treatment numerator/denominator=1831700.0/21098.0
02 Baseline balance	pre_launch	Delivered orders / assigned user	3.414123	3.407574	-0.006549	-0.191817	-0.064827	0.05173	0.8256803902452037	20902	21098	NOT SIGNIFICANT	control numerator/denominator=71362.0/20902.0; treatment numerator/denominator=71893.0/21098.0
02 Baseline balance	pre_launch	Dominant city: Bengaluru (%)	28.949383	29.893829	0.944446	3.262404	0.072871	1.816021	0.033683963748351406	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=605100.0/20902.0; treatment numerator/denominator=630700.0/21098.0
02 Baseline balance	pre_launch	Dominant city: Gurugram (%)	15.630083	15.323727	-0.306356	-1.96004	-0.998191	0.385479	0.3854467422480057	20902	21098	NOT SIGNIFICANT	control numerator/denominator=326700.0/20902.0; treatment numerator/denominator=323300.0/21098.0
02 Baseline balance	pre_launch	Dominant city: Hyderabad (%)	15.43393	15.25737	-0.176559	-1.143969	-0.865988	0.512869	0.6157114487920848	20902	21098	NOT SIGNIFICANT	control numerator/denominator=322600.0/20902.0; treatment numerator/denominator=321900.0/21098.0
02 Baseline balance	pre_launch	Dominant city: Mumbai (%)	25.753516	26.343729	0.590213	2.291776	-0.24928	1.429705	0.16821244921621697	20902	21098	NOT SIGNIFICANT	control numerator/denominator=538300.0/20902.0; treatment numerator/denominator=555800.0/21098.0
02 Baseline balance	pre_launch	Dominant city: No pre-launch city (%)	14.233088	13.181344	-1.051744	-7.389426	-1.709571	-0.393916	0.0017268067030107139	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=297500.0/20902.0; treatment numerator/denominator=278100.0/21098.0
02 Baseline balance	pre_launch	GMV / assigned user (INR)	1972.910632	1961.779445	-11.131187	-0.564201	-46.187266	23.924892	0.5337195978378158	20902	21098	NOT SIGNIFICANT	control numerator/denominator=41237778.03/20902.0; treatment numerator/denominator=41389622.73/21098.0
03 Experiment effects	post_launch	Day orders / assigned user	3.421299	3.453929	0.03263	0.953728	-0.025976	0.091236	0.2751638436123821	20902	21098	NOT SIGNIFICANT	control numerator/denominator=71512.0/20902.0; treatment numerator/denominator=72871.0/21098.0
03 Experiment effects	post_launch	Night AOV (INR)	474.542722	475.535941	0.993219	0.2093	-4.206461	6.192898	0.7081193297091005	20902	21098	NOT SIGNIFICANT	control numerator/denominator=6448561.05/13589.0; treatment numerator/denominator=7491593.21/15754.0
03 Experiment effects	post_launch	Night GMV / assigned user (INR)	308.514068	355.085468	46.5714	15.09539	32.030985	61.111816	3.4541650785742556e-10	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=6448561.05/20902.0; treatment numerator/denominator=7491593.21/21098.0
03 Experiment effects	post_launch	Night conversion (%)	21.175007	21.528107	0.3531	1.667531	-0.430724	1.136923	0.37727289778746476	20902	21098	NOT SIGNIFICANT	control numerator/denominator=442600.0/20902.0; treatment numerator/denominator=454200.0/21098.0
03 Experiment effects	post_launch	Night delivery fees / order (INR)	25	0	-25	-100	-25	-25	0	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=339725.0/13589.0; treatment numerator/denominator=0.0/15754.0
03 Experiment effects	post_launch	Night orders / assigned user	0.650129	0.746706	0.096577	14.854998	0.066961	0.126192	1.6511775941286234e-10	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=13589.0/20902.0; treatment numerator/denominator=15754.0/21098.0
03 Experiment effects	post_launch	Night repeat among night buyers (%)	83.258021	88.110964	4.852944	5.8288	3.405223	6.300664	5.055702941926322e-11	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=368500.0/4426.0; treatment numerator/denominator=400200.0/4542.0
03 Experiment effects	post_launch	Night repeat per assigned user (%)	17.629892	18.968623	1.338731	7.593528	0.599288	2.078173	0.00038760810994587186	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=368500.0/20902.0; treatment numerator/denominator=400200.0/21098.0
03 Experiment effects	post_launch	Night zero-fee orders (%)	0	100	100	NULL	100	100	NULL	20902	21098	NOT TESTED	control numerator/denominator=0.0/13589.0; treatment numerator/denominator=1575400.0/15754.0
03 Experiment effects	post_launch	Signed night refund-timestamp proxy / assigned user (INR)	-12.350362	-12.274399	0.075963	NULL	-1.408942	1.560868	0.9201332476078798	20902	21098	NOT SIGNIFICANT	control numerator/denominator=-258147.26/20902.0; treatment numerator/denominator=-258965.26/21098.0
03 Experiment effects	post_launch	Variable CM before refunds / assigned user (INR)	40.29844	27.821053	-12.477387	-30.962456	-14.155396	-10.799377	4.3060675587587535e-48	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=842317.9902/20902.0; treatment numerator/denominator=586968.5802/21098.0
03 Experiment effects	post_launch	Variable CM before refunds / order (INR)	61.985281	37.258384	-24.726898	-39.891563	-25.868058	-23.585737	0	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=842317.9902/13589.0; treatment numerator/denominator=586968.5802/15754.0
03 Experiment effects	post_launch	Variable CM refund-timestamp PROXY / assigned user (INR)	37.58136	25.120686	-12.460675	-33.156529	-14.170027	-10.751322	2.733800100164171e-46	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=785525.593/20902.0; treatment numerator/denominator=529996.223/21098.0
03 Experiment effects	post_launch	Variable CM refund-timestamp PROXY / order (INR)	57.80599	33.64201	-24.16398	-41.801862	-25.410452	-22.917508	7.9142231e-316	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=785525.593/13589.0; treatment numerator/denominator=529996.223/15754.0
04 Weekly novelty	week_01	Night AOV (INR)	463.487981	472.900437	9.412457	2.030788	-4.717312	23.542225	0.19168273255698567	20902	21098	NOT SIGNIFICANT	control numerator/denominator=768926.56/1659.0; treatment numerator/denominator=1081523.3/2287.0
04 Weekly novelty	week_01	Night conversion (%)	6.611807	8.574272	1.962465	29.681218	1.456279	2.468651	3.016837032808957e-14	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=138200.0/20902.0; treatment numerator/denominator=180900.0/21098.0
04 Weekly novelty	week_01	Night orders / assigned user	0.07937	0.108399	0.029029	36.573467	0.022237	0.03582	5.500809093354665e-17	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=1659.0/20902.0; treatment numerator/denominator=2287.0/21098.0
04 Weekly novelty	week_01	Variable CM before refunds / assigned user (INR)	4.737849	3.970143	-0.767706	-16.203678	-1.203662	-0.33175	0.0005577010452159978	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=99030.5176/20902.0; treatment numerator/denominator=83762.0794/21098.0
04 Weekly novelty	week_02	Night AOV (INR)	481.887162	479.877553	-2.009609	-0.417029	-16.75457	12.735353	0.7893723553631052	20902	21098	NOT SIGNIFICANT	control numerator/denominator=794631.93/1649.0; treatment numerator/denominator=1015900.78/2117.0
04 Weekly novelty	week_02	Night conversion (%)	6.745766	8.142952	1.397186	20.712044	0.895373	1.898999	4.85188890225251e-8	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=141000.0/20902.0; treatment numerator/denominator=171800.0/21098.0
04 Weekly novelty	week_02	Night orders / assigned user	0.078892	0.100341	0.021449	27.188181	0.014909	0.027989	1.299028017431357e-10	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=1649.0/20902.0; treatment numerator/denominator=2117.0/21098.0
04 Weekly novelty	week_02	Variable CM before refunds / assigned user (INR)	5.012359	3.835649	-1.17671	-23.476178	-1.613814	-0.739607	1.32051495013975e-7	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=104768.3336/20902.0; treatment numerator/denominator=80924.52/21098.0
04 Weekly novelty	week_03	Night AOV (INR)	475.051456	472.808275	-2.243181	-0.472197	-16.294372	11.808011	0.7543602672495914	20902	21098	NOT SIGNIFICANT	control numerator/denominator=845116.54/1779.0; treatment numerator/denominator=951290.25/2012.0
04 Weekly novelty	week_03	Night conversion (%)	7.085446	7.668973	0.583527	8.235571	0.083597	1.083457	0.022154809204353528	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=148100.0/20902.0; treatment numerator/denominator=161800.0/21098.0
04 Weekly novelty	week_03	Night orders / assigned user	0.085111	0.095364	0.010253	12.046574	0.003652	0.016854	0.002332165035088119	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=1779.0/20902.0; treatment numerator/denominator=2012.0/21098.0
04 Weekly novelty	week_03	Variable CM before refunds / assigned user (INR)	5.26236	3.50683	-1.75553	-33.360134	-2.185996	-1.325064	1.3288675177145223e-15	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=109993.852/20902.0; treatment numerator/denominator=73987.0944/21098.0
04 Weekly novelty	week_04	Night AOV (INR)	472.083087	475.264675	3.181588	0.673947	-11.546615	17.90979	0.6720096159130805	20902	21098	NOT SIGNIFICANT	control numerator/denominator=779881.26/1652.0; treatment numerator/denominator=906805.0/1908.0
04 Weekly novelty	week_04	Night conversion (%)	6.745766	7.484122	0.738356	10.94547	0.246731	1.229981	0.0032442450017301514	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=141000.0/20902.0; treatment numerator/denominator=157900.0/21098.0
04 Weekly novelty	week_04	Night orders / assigned user	0.079035	0.090435	0.0114	14.423409	0.005114	0.017685	0.000378507345004168	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=1652.0/20902.0; treatment numerator/denominator=1908.0/21098.0
04 Weekly novelty	week_04	Variable CM before refunds / assigned user (INR)	4.86708	3.368117	-1.498963	-30.797988	-1.91619	-1.081736	1.9141589016814924e-12	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=101731.6968/20902.0; treatment numerator/denominator=71060.5318/21098.0
04 Weekly novelty	week_05	Night AOV (INR)	474.593785	476.59306	1.999275	0.42126	-13.214328	17.212877	0.7967420138896005	20902	21098	NOT SIGNIFICANT	control numerator/denominator=794944.59/1675.0; treatment numerator/denominator=887892.87/1863.0
04 Weekly novelty	week_05	Night conversion (%)	6.78404	7.313489	0.52945	7.804341	0.039903	1.018996	0.034029524119588886	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=141800.0/20902.0; treatment numerator/denominator=154300.0/21098.0
04 Weekly novelty	week_05	Night orders / assigned user	0.080136	0.088302	0.008166	10.190613	0.001854	0.014479	0.011228967727275286	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=1675.0/20902.0; treatment numerator/denominator=1863.0/21098.0
04 Weekly novelty	week_05	Variable CM before refunds / assigned user (INR)	4.964057	3.313681	-1.650376	-33.246515	-2.076409	-1.224342	3.163979205048279e-14	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=103758.709/20902.0; treatment numerator/denominator=69912.036/21098.0
04 Weekly novelty	week_06	Night AOV (INR)	476.860699	478.637937	1.777238	0.372695	-13.176198	16.730675	0.8158044874206434	20902	21098	NOT SIGNIFICANT	control numerator/denominator=812093.77/1703.0; treatment numerator/denominator=925685.77/1934.0
04 Weekly novelty	week_06	Night conversion (%)	6.889293	7.540999	0.651706	9.459697	0.15688	1.146533	0.009841513309022918	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=144000.0/20902.0; treatment numerator/denominator=159100.0/21098.0
04 Weekly novelty	week_06	Night orders / assigned user	0.081475	0.091667	0.010192	12.509288	0.003811	0.016573	0.001744145602499065	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=1703.0/20902.0; treatment numerator/denominator=1934.0/21098.0
04 Weekly novelty	week_06	Variable CM before refunds / assigned user (INR)	5.097161	3.470273	-1.626888	-31.917525	-2.057789	-1.195986	1.3733829542574546e-13	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=106540.8534/20902.0; treatment numerator/denominator=73215.8238/21098.0
04 Weekly novelty	week_07	Night AOV (INR)	473.593185	472.202457	-1.390728	-0.293655	-16.28836	13.506903	0.8548237921594503	20902	21098	NOT SIGNIFICANT	control numerator/denominator=810317.94/1711.0; treatment numerator/denominator=876407.76/1856.0
04 Weekly novelty	week_07	Night conversion (%)	6.769687	7.190255	0.420568	6.212516	-0.066782	0.907917	0.090762344126142	20902	21098	NOT SIGNIFICANT	control numerator/denominator=141500.0/20902.0; treatment numerator/denominator=151700.0/21098.0
04 Weekly novelty	week_07	Night orders / assigned user	0.081858	0.08797	0.006112	7.46685	-0.000305	0.01253	0.06194723391745099	20902	21098	NOT SIGNIFICANT	control numerator/denominator=1711.0/20902.0; treatment numerator/denominator=1856.0/21098.0
04 Weekly novelty	week_07	Variable CM before refunds / assigned user (INR)	5.049021	3.217638	-1.831383	-36.272038	-2.254664	-1.408102	2.278754659487337e-17	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=105534.6448/20902.0; treatment numerator/denominator=67885.7352/21098.0
04 Weekly novelty	week_08	Night AOV (INR)	478.505656	476.132515	-2.37314	-0.495948	-17.342088	12.595807	0.7560076067734584	20902	21098	NOT SIGNIFICANT	control numerator/denominator=842648.46/1761.0; treatment numerator/denominator=846087.48/1777.0
04 Weekly novelty	week_08	Night conversion (%)	7.166778	6.924827	-0.241951	-3.376012	-0.731481	0.247579	0.3326867826673422	20902	21098	NOT SIGNIFICANT	control numerator/denominator=149800.0/20902.0; treatment numerator/denominator=146100.0/21098.0
04 Weekly novelty	week_08	Night orders / assigned user	0.08425	0.084226	-0.000024	-0.028864	-0.006317	0.006268	0.9939562171059817	20902	21098	NOT SIGNIFICANT	control numerator/denominator=1761.0/20902.0; treatment numerator/denominator=1777.0/21098.0
04 Weekly novelty	week_08	Variable CM before refunds / assigned user (INR)	5.308553	3.138722	-2.169831	-40.874248	-2.594902	-1.74476	1.4791181581305286e-23	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=110959.383/20902.0; treatment numerator/denominator=66220.7596/21098.0
04 Weekly novelty	week_09	Night AOV (INR)	NULL	NULL	NULL	NULL	NULL	NULL	NULL	20902	21098	NOT TESTED	control numerator/denominator=0.0/0.0; treatment numerator/denominator=0.0/0.0
04 Weekly novelty	week_09	Night conversion (%)	0	0	0	NULL	0	0	0.9999999989503827	20902	21098	NOT SIGNIFICANT	control numerator/denominator=0.0/20902.0; treatment numerator/denominator=0.0/21098.0
04 Weekly novelty	week_09	Night orders / assigned user	0	0	0	NULL	0	0	0.9999999989503827	20902	21098	NOT SIGNIFICANT	control numerator/denominator=0.0/20902.0; treatment numerator/denominator=0.0/21098.0
04 Weekly novelty	week_09	Variable CM before refunds / assigned user (INR)	0	0	0	NULL	0	0	0.9999999989503827	20902	21098	NOT SIGNIFICANT	control numerator/denominator=0.0/20902.0; treatment numerator/denominator=0.0/21098.0
05 Novelty significance	weeks_07_08_vs_01_02	Late minus early night orders/user/week	0.003923	-0.018272	-0.022195	NULL	-0.027894	-0.016496	2.3191688311906775e-14	20902	21098	SIGNIFICANT (unadjusted)	control numerator/denominator=82.0/20902.0; treatment numerator/denominator=-385.5/21098.0

```

</details>

[↑ Back to overview](#experiment-at-a-glance) · [← Project overview](../README.md)
