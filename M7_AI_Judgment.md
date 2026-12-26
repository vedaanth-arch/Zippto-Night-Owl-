[← Project overview](../README.md)

# M7 — AI Judgment

**Zippto Night Owl | India AI Open 2026**

I used ChatGPT as a second pair of eyes while working on this project. It helped me turn business questions into SQL, think through edge cases, interpret statistical results and plan the Power BI visuals. However, I did not treat an AI-generated query or conclusion as evidence on its own. The numbers had to come from the dataset and make sense in the context of the business.

## Where AI helped and how I checked it

| Task | How AI helped | What I checked against my results |
|---|---|---|
| [Data quality](M1_Data_Quality.md) | Designed profiling and cleaning queries. | **340,249 − 1,133 − 911 − 2,558 = 335,647** canonical records, including 316,981 delivered orders. The final duplicate-ID count was zero. |
| [Timestamp normalization](M1_Data_Quality.md#q5-timestamp-normalization) | Suggested a common IST timeline for the night window. | The original timestamp text contained 102,224 UTC rows and 238,025 local rows. The counts reconcile to the raw total; the normalized timestamp checks reported no invalid values. |
| [Unit economics](M2_Unit_Economics.md) | Helped break down revenue, rider, packaging and night-store expenses. | The preliminary night model reconciles: ₹32,53,201.95 − ₹40,04,895 = **−₹7,51,693.05**. Arithmetic reconciliation is not the same as validating the underlying refund allocation. |
| [Experiment](M4_Experiment_Analysis.md) | Helped structure the experiment SQL and statistical tests. | Both groups together had 42,000 assigned users. Their 13,589 and 15,754 night orders add up to 29,343. I compared orders per assigned user, not raw group totals. |

## Where AI got it wrong

One of the AI-generated profiling queries was meant to show the source schema. Instead, the schema section of my executed output returned tables named `_cache_1798042033633_3` and columns such as `case_id` and `result`. Those were cached query results, not the original orders table.

The query ran successfully, but it answered the wrong question. I could not use that output as proof of the source schema. A better, explicit DuckDB check is:

```sql
DESCRIBE SELECT * FROM read_csv_auto('orders.csv', all_varchar = true);
```

This inspects the original CSV fields as text. It is a proposed replacement for the faulty schema check; I have not recorded a fresh execution of it here.

Another important limitation was refund attribution. The experiment query's refund-timestamp proxy produced ₹5,17,112.52 in night refunds, while the earlier economics model reported ₹3,78,998.28. These are different definitions. I kept the proxy as a sensitivity check rather than presenting it as a verified original-order refund total.

## What I took from the analysis

More orders do not automatically mean a better business. Free delivery increased night orders per assigned user by **14.85%**, yet the modeled variable contribution per assigned user fell from ₹40.30 to ₹27.82 before refunds and store costs. That is why the recommendation focuses on a controlled, profitable service rather than expanding free delivery.

I remain responsible for the interpretation. Final refund linkage and cost reconciliation, assignment-timing checks and dashboard validation must still be completed before treating every figure as final.

**My biggest takeaway:** AI can make analysis faster, but a successful query, a convincing chart or a polished explanation is not a substitute for checking the data and questioning the result.
