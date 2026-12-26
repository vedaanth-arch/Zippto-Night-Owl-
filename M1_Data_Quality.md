[← Project overview](../README.md)

# M1 — Data Quality & Validation

**Zippto Night Owl | India AI Open 2026 | Data Analyst (Gen AI)**

**Objective:** Establish a trustworthy, deduplicated transaction dataset for night-delivery profitability, customer behaviour and experiment analysis.

## Data quality summary

*60–120 second overview*

| Raw records | Canonical non-test records | Delivered orders (all weeks) | Remaining duplicate IDs |
|---:|---:|---:|---:|
| 340,249 | **335,647** | **316,981** | **0** |

| Data-quality case | Before / affected count | Fix and result |
|---|---:|---|
| [Exact duplicates](#q2-exact-duplicates) | 1,133 excess identical rows | Removed |
| [Conflicting duplicates](#q3-conflicting-duplicates-and-source-systems) | 2,569 excess ID rows after exact deduplication; 2,558 after test exclusion | Normalized business fields; 0 unresolved business conflicts |
| [City spellings](#q4-city-normalization) | 13 raw spellings; 1,794 conflicting IDs before test exclusion | 4 canonical cities; 0 unmapped rows |
| [Mixed timestamps](#q5-timestamp-normalization) | 102,224 UTC; 238,025 local | IST normalization; 0 invalid timestamps; 0 canonical IDs without an imported IST match |
| [Test orders](#q6-test-orders) | 917 raw; 911 after exact deduplication | Excluded; 0 retained |
| [Refund records](#q7-refunds-and-negative-gmv) | 10,128 raw negative-GMV rows | Retained as financial adjustments; 10,005 canonical refund records |
| [Missing values](#q8-missing-values) | 18,921 missing delivery durations; 280,899 missing promo codes | Status-aware treatment; 0 missing delivered-order durations |
| [Status and value checks](#q9-status-and-value-validation) | 3 valid statuses | 0 unknown raw statuses; 0 missing final financial values |
| [Final reconciliation](#q10-final-reconciliation) | 340,249 raw rows | 335,647 canonical non-test records |

**M1 core audit conclusion:** The supplied query outputs demonstrate detection and treatment of the required planted order-data issues. The canonical order set has no repeated IDs or unresolved business-field conflicts. Source provenance is retained for 1,543 multi-source IDs. Refund-to-original-order linkage and supporting-table key integrity are not independently established by these outputs and remain separate validation tasks.

**Scope:** Dataset v1.1; four launch cities; night = 00:00 inclusive to 04:00 exclusive IST; launch = 28 September 2026 at 00:00 IST. Raw normalized timestamp range reported: 3 August 2026 06:00:31 to 23 November 2026 05:03:47 IST.

**Evidence:** Results in this document come from the executed master profiling query, raw-CSV UTC audit and final master validation query supplied on 23 December 2026. SQL blocks contain the corresponding logic, extracted or reorganized for readability; the shorter blocks have not been separately executed. No independent database rerun is claimed.

## Investigations

Read each case in the same order: **Question → Solution → Query → Output → Explanation → Validation.** SQL is collapsed to preserve the quick-reading experience.

> To reproduce case queries that reference CTEs named `raw`, `exact_dedup`, `normalized`, `non_test`, `business_conflicts` or `canonical`, copy the [shared SQL prefix](#shared-sql-prefix) and append the relevant SELECT (without a leading WITH). The shared prefix also references the original imported `orders` table for its reconciliation check, so retain the table in your query session. Other queries referencing `orders` run directly against that table. Run in DuckDB with the original CSV available at the stated path.

### Q1. Dataset profiling

**Question:** How much transaction data is available?

**Solution:** Count rows and distinct business identifiers before applying cleaning rules.

<details>
<summary>Query</summary>

```sql
SELECT COUNT(*) AS raw_rows,
       COUNT(DISTINCT order_id) AS unique_order_ids,
       COUNT(DISTINCT customer_id) AS unique_customers,
       COUNT(DISTINCT store_id) AS unique_stores,
       COUNT(DISTINCT rider_id) AS unique_riders
FROM orders;
```

</details>

**Output**

| Raw records | Unique order IDs | Customers | Stores | Riders |
|---:|---:|---:|---:|---:|
| 340,249 | 336,547 | 40,403 | 28 | 240 |

**Explanation:** Raw rows are not necessarily unique transactions; the gap between record count and distinct IDs reveals repeated order records.

**Validation:** No missing order/customer/store/rider IDs were reported in raw data. All 15 order columns were profiled.

### Q2. Exact duplicates

**Question:** How many identical records inflate counts?

**Solution:** Remove only complete row copies using `SELECT DISTINCT *` before handling test transactions or conflicting IDs.

<details>
<summary>Query (append to shared SQL prefix)</summary>

```sql
SELECT (SELECT COUNT(*) FROM raw) AS raw_rows,
       (SELECT COUNT(*) FROM exact_dedup) AS distinct_rows,
       (SELECT COUNT(*) FROM raw) -
       (SELECT COUNT(*) FROM exact_dedup) AS exact_excess;
```

</details>

**Output:** 340,249 raw rows → 339,116 exact-deduplicated rows; **1,133 removed**.

**Explanation:** Exact copies repeat order metrics without introducing new information. Different representations of a transaction need separate investigation.

**Validation:** Both the imported-table profiling and original-CSV validation reported 1,133 exact excess rows. The resulting count reconciles with the raw total.

### Q3. Conflicting duplicates and source systems

**Question:** Do repeated order IDs disagree on financial or operational fields?

**Solution:** Normalize city and timestamp fields, exclude tests, compare distinct business records and retain all observed source labels. Do not select an arbitrary source as authoritative.

<details>
<summary>Query — original conflict profiling and final resolution</summary>

```sql
-- Original imported-table investigation, before test exclusion:
WITH d AS (SELECT DISTINCT * FROM orders),
conflicts AS (
    SELECT order_id,
           COUNT(DISTINCT city) AS city_versions,
           COUNT(DISTINCT source_system) AS source_versions,
           COUNT(DISTINCT gmv) AS gmv_versions,
           COUNT(DISTINCT status) AS status_versions,
           COUNT(DISTINCT customer_id) AS customer_versions,
           COUNT(DISTINCT store_id) AS store_versions,
           COUNT(DISTINCT rider_id) AS rider_versions,
           COUNT(DISTINCT created_at) AS timestamp_versions,
           COUNT(DISTINCT discount) AS discount_versions,
           COUNT(DISTINCT delivery_fee) AS fee_versions,
           COUNT(DISTINCT promo_code) AS promo_versions,
           COUNT(DISTINCT promised_minutes) AS promised_versions,
           COUNT(DISTINCT delivered_minutes) AS duration_versions,
           COUNT(DISTINCT is_test) AS test_versions
    FROM d
    GROUP BY order_id
    HAVING COUNT(*) > 1
)
SELECT COUNT(*) AS repeated_ids,
       COUNT(*) FILTER (WHERE city_versions > 1) AS city_conflicts,
       COUNT(*) FILTER (WHERE source_versions > 1) AS source_conflicts,
       COUNT(*) FILTER (WHERE gmv_versions > 1) AS gmv_conflicts,
       COUNT(*) FILTER (WHERE status_versions > 1) AS status_conflicts,
       COUNT(*) FILTER (WHERE customer_versions > 1) AS customer_conflicts,
       COUNT(*) FILTER (WHERE store_versions > 1) AS store_conflicts,
       COUNT(*) FILTER (WHERE rider_versions > 1) AS rider_conflicts,
       COUNT(*) FILTER (WHERE timestamp_versions > 1) AS timestamp_conflicts,
       COUNT(*) FILTER (WHERE discount_versions > 1) AS discount_conflicts,
       COUNT(*) FILTER (WHERE fee_versions > 1) AS fee_conflicts,
       COUNT(*) FILTER (WHERE promo_versions > 1) AS promo_conflicts,
       COUNT(*) FILTER (WHERE promised_versions > 1) AS promised_conflicts,
       COUNT(*) FILTER (WHERE duration_versions > 1) AS duration_conflicts,
       COUNT(*) FILTER (WHERE test_versions > 1) AS test_conflicts
FROM conflicts;
```

```sql
-- Append to the shared SQL prefix for the final checks:
SELECT
    (SELECT COUNT(*) FROM non_test) -
    (SELECT COUNT(DISTINCT order_id) FROM non_test) AS excess_non_test,
    (SELECT COUNT(*) FROM business_conflicts) AS unresolved_business_ids,
    (SELECT COUNT(*) FROM source_audit WHERE source_count > 1) AS multi_source_ids,
    COUNT(*) - COUNT(DISTINCT order_id) AS final_excess_ids
FROM canonical;
```

```sql
-- Append to the shared SQL prefix for provenance distribution:
SELECT source_systems, COUNT(*) AS records
FROM canonical
GROUP BY source_systems;
```

</details>

**Output**

| Metric | Count |
|---|---:|
| Excess order-ID rows in raw data | 3,702 |
| Excess ID rows after exact deduplication | 2,569 |
| IDs with city conflicts (before test exclusion) | 1,794 |
| IDs with source conflicts (before test exclusion) | 1,547 |
| Excess ID rows after test exclusion | 2,558 |
| Multi-source IDs after test exclusion | 1,543 |
| Remaining duplicate IDs / unresolved business conflicts | **0 / 0** |

The initial column-wise audit reported zero non-null-value conflicts in the other 12 non-key fields. Final canonical source labels: app 233,986; legacy_pos 100,118; both 1,543.

**Explanation:** Different source labels do not necessarily represent different transactions. Preserve provenance without double-counting or inventing the original source.

**Validation:** Final normalization and comparison returned zero unresolved business conflicts and zero excess IDs. Source attribution remains ambiguous for the 1,543 multi-source IDs.

### Q4. City normalization

**Question:** Do spelling variations split city-level metrics?

**Solution:** Apply lowercase/trim and map aliases to Bengaluru, Gurugram, Hyderabad and Mumbai. The mapping is implemented in the shared SQL prefix.

<details>
<summary>Query</summary>

```sql
-- Raw aliases:
SELECT city, COUNT(*) AS records
FROM orders GROUP BY city ORDER BY city;
```

```sql
-- Append to shared SQL prefix:
SELECT city, COUNT(*) AS records
FROM canonical GROUP BY city ORDER BY city;

-- Run separately with the shared prefix for intermediate counts:
SELECT city, COUNT(*) AS records
FROM normalized GROUP BY city ORDER BY city;
```

</details>

**Output**

| Canonical city | Intermediate records after exact deduplication | Final canonical records |
|---|---:|---:|
| Bengaluru | 114,624 | 113,433 |
| Gurugram | 60,754 | 60,086 |
| Hyderabad | 59,999 | 59,412 |
| Mumbai | 103,739 | 102,716 |
| **Total** | **339,116** | **335,647** |

Raw examples: BLR/Bangalore/Bengaluru, Bombay/Mumbai, Gurgaon/Gurugram, Hyd/Hyderabad; case and trailing-space variants were also detected.

**Explanation:** City normalization ensures all transactions contribute to the correct city-level totals.

**Validation:** 13 raw labels became 4 cities; unmapped canonical city records = 0; unresolved city conflicts after normalization and test exclusion = 0.

### Q5. Timestamp normalization

**Question:** Are UTC and IST timestamps classified consistently?

**Solution:** Read original timestamp strings from the CSV. Convert explicitly offset timestamps to IST; preserve timezone-free timestamps as local IST according to the brief. Never infer raw timestamp format from imported TIMESTAMPTZ values.

<details>
<summary>Query — raw timestamp-format audit</summary>

```sql
WITH raw_csv AS (
    SELECT * FROM read_csv_auto('orders.csv', all_varchar = true)
)
SELECT COUNT(*) AS total_records,
       COUNT(*) FILTER (
           WHERE REGEXP_MATCHES(TRIM(created_at), '(Z|[+]00:00|[+]0000)$')
       ) AS original_utc_rows,
       COUNT(*) FILTER (
           WHERE created_at IS NOT NULL
             AND NOT REGEXP_MATCHES(
                 TRIM(created_at), '(Z|[+-][0-9]{2}:?[0-9]{2})$')
       ) AS local_timestamp_rows,
       COUNT(*) FILTER (WHERE created_at IS NULL) AS missing_timestamps
FROM raw_csv;
```

```sql
-- Append to shared SQL prefix for validation:
SELECT (SELECT COUNT(*) FROM normalized
        WHERE created_at_ist IS NULL) AS invalid_timestamps,
       (SELECT COUNT(*) FROM timestamp_mismatches) AS mismatched_canonical_ids,
       MIN(created_at_ist) AS earliest_ist,
       MAX(created_at_ist) AS latest_ist,
       COUNT(*) FILTER (
           WHERE created_at_ist < TIMESTAMP '2026-08-01'
              OR created_at_ist >= TIMESTAMP '2026-11-24'
       ) AS outside_assumed_window
FROM normalized;
```

</details>

**Output:** UTC 102,224 (30.04%); local 238,025 (69.96%); missing timestamps 0. Earliest: 2026-08-03 06:00:31 IST; latest: 2026-11-23 05:03:47 IST.

**Explanation:** A UTC timestamp at 18:30 corresponds to 00:00 IST the next day. Incorrect conversion changes night classification and launch-week metrics.

**Validation:** Zero invalid normalized timestamps; zero rows outside the assumed 1 August–24 November exclusive window; every canonical ID had at least one matching imported IST timestamp. This last test is ID-level, not a row-by-row proof of every duplicate's imported representation.

### Q6. Test orders

**Question:** Are artificial transactions affecting business metrics?

**Solution:** Exclude `is_test = TRUE` after exact deduplication, with invalid flags checked separately.

<details>
<summary>Query (append to shared SQL prefix)</summary>

```sql
SELECT
    (SELECT COUNT(*) FROM raw
     WHERE TRY_CAST(is_test AS BOOLEAN) = TRUE) AS raw_test,
    (SELECT COUNT(*) FROM exact_dedup
     WHERE TRY_CAST(is_test AS BOOLEAN) = TRUE) AS dedup_test,
    (SELECT COUNT(*) FROM normalized
     WHERE is_test IS NULL) AS invalid_flags,
    COUNT(*) FILTER (WHERE is_test = TRUE) AS remaining_test
FROM non_test;
```

</details>

**Output:** 917 raw test rows; 911 after exact deduplication; 0 invalid/missing test flags; 0 retained test rows.

**Explanation:** Six raw test copies were already removed at the exact-deduplication stage. Excluding only the 911 remaining test records avoids double subtraction.

**Validation:** 339,116 − 911 = 338,205 intermediate real-transaction rows.

### Q7. Refunds and negative GMV

**Question:** Are negative values genuine refund adjustments rather than invalid sales?

**Solution:** Retain refunded transactions as negative financial adjustments, while keeping them separate from delivered-order counts. Validate their signs before financial aggregation.

<details>
<summary>Query — refund count and sign checks</summary>

```sql
-- Raw profiling:
SELECT COUNT(*) FILTER (WHERE status = 'REFUNDED') AS refund_rows,
       COUNT(*) FILTER (WHERE gmv < 0) AS negative_gmv_rows,
       ROUND(SUM(gmv) FILTER (WHERE status = 'REFUNDED'), 2)
           AS refunded_gmv
FROM orders;
```

```sql
-- Append to shared SQL prefix:
SELECT COUNT(*) FILTER (WHERE status = 'REFUNDED') AS refund_rows,
       ROUND(SUM(gmv) FILTER (WHERE status = 'REFUNDED'), 2)
           AS refunded_gmv,
       COUNT(*) FILTER (
           WHERE status = 'REFUNDED' AND gmv >= 0
       ) AS invalid_refund_sign,
       COUNT(*) FILTER (
           WHERE status <> 'REFUNDED' AND gmv < 0
       ) AS negative_non_refund
FROM canonical;
```

</details>

**Output**

| Metric | Raw | After exact dedup + test exclusion | Canonical |
|---|---:|---:|---:|
| Refund records | 10,128 | 10,086 | 10,005 |
| Refunded GMV (₹, signed) | −3,414,789.14 | — | −3,374,553.45 |

**Explanation:** Net GMV adds the signed negative refund adjustment; subtracting the negative value again would overstate GMV.

**Validation:** Zero final non-negative refund rows and zero negative GMV outside refunded status. Refund-to-original-order linkage, cohort attribution and fee/discount reversals require separately verified rules; the sign audit alone does not establish them.

### Q8. Missing values

**Question:** Do incomplete records invalidate delivery and financial metrics?

**Solution:** Retain expected missing delivery durations for cancelled/refunded records. Retain missing promotion codes as unknown/absent values rather than imputing a promotion.

<details>
<summary>Query</summary>

```sql
SELECT COUNT(*) - COUNT(delivered_minutes) AS missing_duration,
       COUNT(*) - COUNT(promo_code) AS missing_promo,
       COUNT(*) - COUNT(promised_minutes) AS missing_promised,
       COUNT(*) - COUNT(order_id) AS missing_order_id,
       COUNT(*) - COUNT(customer_id) AS missing_customer,
       COUNT(*) - COUNT(store_id) AS missing_store,
       COUNT(*) - COUNT(rider_id) AS missing_rider,
       COUNT(*) - COUNT(city) AS missing_city,
       COUNT(*) - COUNT(created_at) AS missing_timestamp,
       COUNT(*) - COUNT(source_system) AS missing_source,
       COUNT(*) - COUNT(status) AS missing_status,
       COUNT(*) - COUNT(gmv) AS missing_gmv,
       COUNT(*) - COUNT(discount) AS missing_discount,
       COUNT(*) - COUNT(delivery_fee) AS missing_fee,
       COUNT(*) - COUNT(is_test) AS missing_test_flag
FROM orders;

SELECT status, COUNT(*) AS missing_duration
FROM orders
WHERE delivered_minutes IS NULL
GROUP BY status;
```

```sql
-- Append to shared SQL prefix:
SELECT COUNT(*) FILTER (
           WHERE status = 'DELIVERED' AND delivered_minutes IS NULL
       ) AS missing_delivered_duration,
       COUNT(*) FILTER (
           WHERE gmv IS NULL OR discount IS NULL OR delivery_fee IS NULL
       ) AS missing_financial_values
FROM canonical;
```

</details>

**Output:** 18,921 raw missing durations (8,793 cancelled + 10,128 refunded); 280,899 missing promo codes. All other 13 order fields had zero raw NULL values.

**Explanation:** Missing durations for unsuccessful or refunded transactions are not grounds for dropping real orders. Use delivered transactions for on-time metrics.

**Validation:** Zero delivered orders with missing delivery duration and zero canonical missing financial values. Missing promotion codes do not prove whether any alternative promotion was applied.

### Q9. Status and value validation

**Question:** Are status, financial and delivery values internally consistent?

**Solution:** Keep valid statuses separate and check numerical ranges and sign constraints. Only delivered orders enter delivered-volume measures.

<details>
<summary>Query — raw checks and canonical outputs</summary>

```sql
SELECT COUNT(*) FILTER (WHERE status IS NULL OR
           UPPER(TRIM(status)) NOT IN ('DELIVERED','CANCELLED','REFUNDED'))
           AS unknown_status,
       COUNT(*) FILTER (WHERE discount < 0) AS negative_discount,
       COUNT(*) FILTER (WHERE delivery_fee < 0) AS negative_fee,
       COUNT(*) FILTER (WHERE promised_minutes < 0) AS negative_promised,
       COUNT(*) FILTER (WHERE delivered_minutes < 0) AS negative_delivered,
       MIN(gmv) AS min_gmv, MAX(gmv) AS max_gmv, ROUND(AVG(gmv),2) AS avg_gmv
FROM orders;
```

```sql
-- Append to shared SQL prefix:
SELECT status, COUNT(*) AS records
FROM canonical GROUP BY status;

-- Run separately with the shared prefix:
SELECT COUNT(*) FILTER (
           WHERE status = 'DELIVERED' AND gmv <= 0
       ) AS invalid_delivered_gmv,
       COUNT(*) FILTER (
           WHERE promised_minutes IS NULL OR promised_minutes < 0
       ) AS invalid_promised_duration,
       ROUND(SUM(gmv) FILTER (WHERE status = 'DELIVERED'), 2)
           AS delivered_gmv
FROM canonical;
```

</details>

**Output**

| Order status | Raw | Intermediate (exact dedup + test exclusion) | Canonical |
|---|---:|---:|---:|
| Delivered | 321,328 | 319,394 | 316,981 |
| Cancelled | 8,793 | 8,725 | 8,661 |
| Refunded | 10,128 | 10,086 | 10,005 |
| **Total** | **340,249** | **338,205** | **335,647** |

Raw GMV minimum −₹3,166.67, maximum ₹4,088.40, average ₹538.10. Canonical delivered GMV ₹179,631,206.20.

**Explanation:** Refunds, cancellations and fulfilled orders have different operational and financial meanings.

**Validation:** Initial checks found zero unknown statuses, negative discounts, negative delivery fees or negative delivery/promised durations. Final checks found zero delivered non-positive GMV or invalid/missing promised durations.

### Q10. Final reconciliation

**Question:** Can every removed record be accounted for?

**Solution:** Reconcile exact copies, test exclusions and remaining duplicate representations in their actual cleaning order.

<details>
<summary>Query (append to shared SQL prefix)</summary>

```sql
SELECT (SELECT COUNT(*) FROM raw) AS raw_rows,
       (SELECT COUNT(*) FROM raw) -
           (SELECT COUNT(*) FROM exact_dedup) AS removed_exact,
       (SELECT COUNT(*) FROM exact_dedup) -
           (SELECT COUNT(*) FROM non_test) AS removed_test_after_exact,
       (SELECT COUNT(*) FROM non_test) -
           (SELECT COUNT(*) FROM canonical) AS remaining_redundant_rows,
       COUNT(*) AS canonical_rows,
       COUNT(DISTINCT order_id) AS distinct_canonical_ids
FROM canonical;
```

```sql
-- Append to shared SQL prefix:
SELECT CASE WHEN EXTRACT(HOUR FROM created_at_ist) < 4
            THEN 'Night' ELSE 'Day' END AS hour_band,
       COUNT(*) AS delivered_orders
FROM canonical
WHERE status = 'DELIVERED'
  AND created_at_ist >= TIMESTAMP '2026-09-28'
GROUP BY hour_band;
```

</details>

**Output**

| Stage | Rows |
|---|---:|
| Raw | 340,249 |
| Exact duplicates removed | −1,133 |
| After exact deduplication | 339,116 |
| Test records excluded | −911 |
| Intermediate non-test records | 338,205 |
| Redundant non-test ID rows collapsed | −2,558 |
| **Final canonical records** | **335,647** |

Final delivered orders since launch: 173,726 (29,343 night; 144,383 day).

**Explanation:** Raw excess order-ID rows = 3,702; duplicate rows eliminated in the actual sequential pipeline = 1,133 + 2,558 = 3,691. These counts differ because the raw excess includes repeated test IDs. Do not interchange the two definitions.

**Validation:** The stage counts reconcile exactly; final status and city totals both equal 335,647; final repeated ID count and unresolved business conflicts = 0.

## Outstanding checks and limitations

| Check | Status |
|---|---|
| Refund-to-original-order linkage | Refund signs/counts validated; matching key and unmatched count still need query evidence for downstream net GMV by time band/city. |
| Supporting-table key integrity | Available files identified; customer, store, rider and experiment joins have not been independently validated by the supplied queries. |
| Source-system truth | All observed labels preserved; no authoritative source inferred for 1,543 multi-source IDs. |
| Timestamp import | ID-level IST comparison passed; local strings assumed IST according to the problem statement. |
| Database schema discovery | Information-schema query returned cached result columns instead of source-table schemas. Use original CSV headers or explicit DESCRIBE in follow-up. |

Identified source files: `orders.csv`, `customers.csv`, `stores.csv`, `riders.csv`, `experiment_assignment.csv`, `cost_rider_by_hour.csv`.

## Shared SQL prefix

<details>
<summary>Expand normalization, canonical deduplication and validation CTEs</summary>

The following read-only DuckDB CTE prefix extracts the demonstrated final master query logic into reusable form. Append a case SELECT directly after the closing parenthesis, without a semicolon between CTEs and SELECT. Paths are relative to the directory containing the dataset.

```sql
WITH raw AS (
    SELECT *
    FROM read_csv_auto('orders.csv', all_varchar = true)
),
exact_dedup AS (
    SELECT DISTINCT * FROM raw
),
normalized AS (
    SELECT
        order_id, customer_id, store_id, rider_id,
        CASE
            WHEN LOWER(TRIM(city)) IN ('bengaluru','bangalore','blr')
                THEN 'Bengaluru'
            WHEN LOWER(TRIM(city)) IN ('mumbai','bombay','bom')
                THEN 'Mumbai'
            WHEN LOWER(TRIM(city)) IN ('gurugram','gurgaon','ggn')
                THEN 'Gurugram'
            WHEN LOWER(TRIM(city)) IN ('hyderabad','hyd')
                THEN 'Hyderabad'
            ELSE NULL
        END AS city,
        CASE
            WHEN REGEXP_MATCHES(
                TRIM(created_at),
                '(Z|[+-][0-9]{2}:?[0-9]{2})$')
            THEN TRY_CAST(created_at AS TIMESTAMPTZ)
                 AT TIME ZONE 'Asia/Kolkata'
            ELSE TRY_CAST(created_at AS TIMESTAMP)
        END AS created_at_ist,
        LOWER(TRIM(source_system)) AS source_system,
        UPPER(TRIM(status)) AS status,
        TRY_CAST(gmv AS DECIMAL(18,2)) AS gmv,
        TRY_CAST(discount AS DECIMAL(18,2)) AS discount,
        TRY_CAST(delivery_fee AS DECIMAL(18,2)) AS delivery_fee,
        promo_code,
        TRY_CAST(promised_minutes AS DOUBLE) AS promised_minutes,
        TRY_CAST(delivered_minutes AS DOUBLE) AS delivered_minutes,
        TRY_CAST(is_test AS BOOLEAN) AS is_test
    FROM exact_dedup
),
non_test AS (
    SELECT * FROM normalized WHERE is_test = FALSE
),
source_audit AS (
    SELECT order_id,
           COUNT(DISTINCT source_system) AS source_count,
           STRING_AGG(DISTINCT source_system, ', ' ORDER BY source_system)
               AS source_systems
    FROM non_test
    GROUP BY order_id
),
business_records AS (
    SELECT DISTINCT
           order_id, customer_id, store_id, rider_id, city,
           created_at_ist, status, gmv, discount, delivery_fee,
           promo_code, promised_minutes, delivered_minutes
    FROM non_test
),
business_conflicts AS (
    SELECT order_id, COUNT(*) AS versions
    FROM business_records
    GROUP BY order_id
    HAVING COUNT(*) > 1
),
canonical AS (
    SELECT b.*, s.source_systems
    FROM business_records b
    LEFT JOIN source_audit s USING (order_id)
    WHERE NOT EXISTS (
        SELECT 1 FROM business_conflicts c
        WHERE c.order_id = b.order_id
    )
),
imported_timestamps AS (
    SELECT DISTINCT order_id,
           created_at AT TIME ZONE 'Asia/Kolkata' AS imported_ist
    FROM orders
),
timestamp_mismatches AS (
    SELECT c.order_id
    FROM canonical c
    WHERE NOT EXISTS (
        SELECT 1 FROM imported_timestamps i
        WHERE i.order_id = c.order_id
          AND i.imported_ist = c.created_at_ist
    )
)
```

For a standalone canonical dataset inspection, append `SELECT * FROM canonical;`. The original master-query outputs report no quarantined business conflicts. Keep and investigate any such conflicts if this query is rerun with other data.

</details>

---

[↑ Back to 60–120 second overview](#data-quality-summary) · [← Project overview](../README.md)
