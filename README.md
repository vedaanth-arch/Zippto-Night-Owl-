# Zippto Night Owl
### Are late-night orders making or losing money?

**India AI Open 2026 · Round 2 · Data Analyst (Gen AI)**

[Business verdict](#business-verdict) · [All deliverables](#explore-the-project) · [12 business questions](#12-business-questions-and-answers) · [Live dashboard](#live-dashboard) · [CFO memo](docs/M6_CFO_Memo.pdf)

## Business problem

Zippto introduced midnight-to-4 AM grocery delivery across four cities and waived delivery fees for a randomly assigned group of customers. Finance believes these orders lose money; Growth believes they build customer habits.

This project investigates whether the additional demand, repeat purchases and delivery-fee incentives justify the cost of operating at night.

## Dataset at a glance

| **340,249** raw order rows | **316,981** cleaned deliveries | **42,000** assigned experiment users |
|:---:|:---:|:---:|
| 16 weeks of data | 4 cities · 28 stores | 20,902 control · 21,098 free delivery |

**Cities:** Bengaluru, Mumbai, Hyderabad and Gurugram  
**Night:** 00:00–04:00 IST (04:00 excluded) · **Launch:** 28 September 2026  
**Stack:** DuckDB SQL · Power BI · Power Query · Python (Matplotlib) · ChatGPT

[Download the original dataset and brief](https://d2ufls9ug2ki79.cloudfront.net/uploaded/1797833337810-zippto_night_owl_v1.1.zip) · [Data cleaning and validation](docs/M1_Data_Quality.md)

## Business verdict

> **Restructure night delivery. Do not expand blanket free delivery.**  
> Demand is real, but the current modeled night operation does not recover its costs. Retain a focused, cost-tested service and scale only when it achieves sustainable positive contribution.

| Hypothesis | Verdict | Evidence |
|---|---|---|
| CFO: nights burn cash | Supported by the preliminary cost model | [−₹25.62 contribution/order](docs/M2_Unit_Economics.md#q4-contribution-margin) |
| Growth: nights build a habit | Potential, not proven long-term | [85.72% of night buyers ordered twice or more](docs/M3_Business_Questions.md#q08) |
| Free delivery creates value | Volume increased; modeled economics worsened | [+14.85% night orders/user; −30.96% variable CM/user](docs/M4_Experiment_Analysis.md#m405--contribution-margin) |

## Project snapshot

| [Night deliveries](docs/M3_Business_Questions.md#q03) | [Night repeat rate](docs/M3_Business_Questions.md#q08) | [Free-delivery frequency lift](docs/M4_Experiment_Analysis.md#m403--frequency-and-repeat) |
|:---:|:---:|:---:|
| **29,343** (16.89% of post-launch orders) | **85.72%** | **+14.85%** |
| [Night CM/order](docs/M2_Unit_Economics.md#q4-contribution-margin) | [Total modeled night contribution](docs/M2_Unit_Economics.md#q4-contribution-margin) | [Week 8 frequency lift](docs/M4_Experiment_Analysis.md#m406--weekly-novelty-effect) |
| **−₹25.62** | **−₹7.52 lakh** | **−0.03%** |

*Post-launch results. Contribution estimates are preliminary; refund linkage, store-night assumptions and final cost validation remain open. Repeat rate describes night purchasers, not causal long-term retention.*

## Explore the project

| Mandate | Business question | Deliverable |
|:---:|---|---|
| M1 | Can we trust the data? | [Data quality, fixes, queries and validation](docs/M1_Data_Quality.md) |
| M2 | Where is night delivery losing money? | [Unit economics](docs/M2_Unit_Economics.md) · [Executive visual](assets/M2_Executive_Summary.png) |
| M3 | What are the answers to the 12 business questions? | [Clickable 12-question answer grid with SQL](docs/M3_Business_Questions.md#business-answers-at-a-glance) |
| M4 | Did free delivery create sustainable growth? | [Experiment readout, significance, confidence intervals and SQL](docs/M4_Experiment_Analysis.md) |
| M5 | How can stakeholders explore the results? | [Interactive Power BI report](#live-dashboard) |
| M6 | What should management do next? | [One-page CFO decision memo (PDF)](docs/M6_CFO_Memo.pdf) |
| M7 | How was AI used, checked and corrected? | [AI judgment and accountability](docs/M7_AI_Judgment.md) |

## Choose your reading mode

| Audience | Recommended route |
|---|---|
| **Executive · 60 seconds** | [Verdict](#business-verdict) → [Snapshot](#project-snapshot) → [CFO memo](docs/M6_CFO_Memo.pdf) |
| **Analyst · 5 minutes** | [12 business questions](#12-business-questions-and-answers) → [Economics](docs/M2_Unit_Economics.md) → [Experiment](docs/M4_Experiment_Analysis.md) → [Dashboard](#live-dashboard) |
| **Technical reviewer · detailed review** | [Cleaning logic](docs/M1_Data_Quality.md#shared-sql-prefix) → [Financial SQL](docs/M2_Unit_Economics.md#source-level-sql-for-final-validation) → [Experiment master SQL](docs/M4_Experiment_Analysis.md#master-query) → [AI validation](docs/M7_AI_Judgment.md) |

<details>
<summary><strong>View the unit economics waterfall</strong></summary>

[![Preliminary unit economics: revenue to contribution per night order](assets/M2_Executive_Summary.png)](docs/M2_Unit_Economics.md)

The waterfall explains why positive variable contribution becomes a loss after incremental night-store costs.

</details>

## 12 business questions and answers

Each answer links directly to its SQL query, output, explanation and validation in M3. All questions use cleaned, delivered orders in the post-launch period unless stated otherwise.

| # | Business question | Answer | SQL & evidence |
|:---:|---|---|:---:|
| 01 | How many delivered orders are there after cleaning (all 16 weeks)? | **316,981** | [View query](docs/M3_Business_Questions.md#q01) |
| 02 | What is the ranked net GMV (GMV minus refunds) by city since launch? | Pending verified refund-linked city aggregation | [View query](docs/M3_Business_Questions.md#q02) |
| 03 | What percentage of orders since launch are night orders? | **16.89%** (29,343 of 173,726) | [View query](docs/M3_Business_Questions.md#q03) |
| 04 | What is the average order value (GMV) of night and day orders since launch? | Night **₹475.08** · Day **₹575.30** (reported) | [View query](docs/M3_Business_Questions.md#q04) |
| 05 | What is the on-time delivery percentage for night and day orders since launch? | Night **80.31%** · Day **66.58%** (reported) | [View query](docs/M3_Business_Questions.md#q05) |
| 06 | What is contribution margin per order for night and day, including zero-order store-night costs? | Night **−₹25.62** · Day **+₹94.80** (preliminary; day excludes daytime fixed expenses) | [View query](docs/M3_Business_Questions.md#q06) |
| 07 | Which city has the most negative contribution margin per night order? | **Hyderabad: −₹56.49/order** (preliminary) | [View query](docs/M3_Business_Questions.md#q07) |
| 08 | Of customers with a night order since launch, what percentage placed two or more? | **85.72%** (7,687 of 8,968 night buyers) | [View query](docs/M3_Business_Questions.md#q08) |
| 09 | What is refunded GMV as a percentage of GMV for night and day orders since launch? | Night **2.72%** · Day **≈1.81%** (preliminary) | [View query](docs/M3_Business_Questions.md#q09) |
| 10 | How many duplicate order rows were removed? | **3,691** in the cleaning pipeline; **3,702** raw excess-ID rows before test exclusion | [View query](docs/M3_Business_Questions.md#q10) |
| 11 | How many raw rows have UTC timestamps? | **102,224** (30.04% of raw rows) | [View query](docs/M3_Business_Questions.md#q11) |
| 12 | How many night orders per assigned user were placed by free-delivery and control groups, and what was the lift? | Free **0.7467** · Control **0.6501** · Lift **+14.85%** | [View query](docs/M3_Business_Questions.md#q12) |

*Reported and preliminary figures are identified rather than presented as independently verified. Q02 awaits its actual ranked result. Financial answers require the validated refund and cost model.*

[Open the visual 12-question answer grid](docs/M3_Business_Questions.md#business-answers-at-a-glance)

## Live dashboard

**Power BI report:** Public viewing link pending final sharing and validation.

<!-- Insert the verified public Power BI report URL here once published. Do not use the private workspace editing URL. -->

The report is organized around executive performance, city/store economics and customer/experiment behaviour. Before submission, verify the IST hour-band, city, week and experiment-group filters, dynamic contribution margin and drill-down against the cleaned SQL results.

**Reporting package:** [Business answer table](docs/M3_Business_Questions.md) · [CFO memo](docs/M6_CFO_Memo.pdf)

## Reproduce the analysis

1. [Download and extract the supplied dataset](https://d2ufls9ug2ki79.cloudfront.net/uploaded/1797833337810-zippto_night_owl_v1.1.zip).
2. Use DuckDB with the CSVs in the working directory. Preserve the original timestamp text; use [M1's shared SQL](docs/M1_Data_Quality.md#shared-sql-prefix) to normalize and deduplicate.
3. Follow the [M2 financial query prerequisites](docs/M2_Unit_Economics.md#source-level-sql-for-final-validation), then the [M3 shared setup](docs/M3_Business_Questions.md#shared-query-setup) and question-level SQL.
4. Run the [M4 master experiment query](docs/M4_Experiment_Analysis.md#master-query) using all assigned users, including non-buyers. Compare the results with the documented executed output.

<details>
<summary>Repository map</summary>

```text
Zippto-Night-Owl/
├── README.md
├── docs/
│   ├── M1_Data_Quality.md
│   ├── M2_Unit_Economics.md
│   ├── M3_Business_Questions.md
│   ├── M4_Experiment_Analysis.md
│   ├── M6_CFO_Memo.pdf
│   └── M7_AI_Judgment.md
└── assets/
    └── M2_Executive_Summary.png
```

Each analytical document contains the relevant SQL, outputs and explanations. The dashboard is linked from this page rather than duplicated as another report.

</details>
