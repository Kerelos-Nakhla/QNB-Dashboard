# SQL practice: QNB-Dashboard

Status: **written and executed.** 15 queries in [`queries.sql`](queries.sql), every one of them run against the workbooks in [`../Data/`](../Data).

## How to reproduce

```bash
python3 sql/run_queries.py      # loads the workbooks, applies schema.sql, runs every query
```

- **Dialect:** SQLite 3, using window functions and CTEs. The result tables below come from that run, not from estimates.
- **Schema:** [`schema.sql`](schema.sql), one `CREATE TABLE` per workbook, dates stored as ISO text so string comparison and `strftime` work.
- **Loader:** [`run_queries.py`](run_queries.py) reads every `.xlsx` in `../Data/`, creates the tables, inserts the rows, then executes each statement in `queries.sql` in order.
- The same statements run on PostgreSQL and DuckDB; only the quoted identifiers such as `"bank/cash"` need to stay quoted.

## Checklist

- [x] **Q1.** For each city, rank customers by total loan amount on loans marked Defaulted and return the top 3 per city (`ROW_NUMBER` over `fact_loan` joined to `dim_customer` and `dim_loan_status`; `fact_loan` has no `branch_key`, so city is the geographic level it supports). — [query](queries.sql#L8) · [result](#q1)
- [x] **Q2.** Default rate by month and loan type, with the change against the previous month (`LAG`), using `fact_loan.start_date`, `dim_loan_type` and `dim_loan_status`. — [query](queries.sql#L29) · [result](#q2)
- [x] **Q3.** Age defaulted loans by days past `end_date` into 0-30, 31-60, 61-90 and 90+ day buckets per loan type, and show each bucket's share of that loan type's defaulted amount. — [query](queries.sql#L54) · [result](#q3)
- [x] **Q4.** Data-quality check: rows in `fact_loan` whose `customer_key` has no match in `dim_customer`, and `fact_transaction` rows whose `account_key` has no match in `fact_account`. — [query](queries.sql#L75) · [result](#q4)
- [x] **Q5.** Month-by-month retention: the share of customers who transacted in a month and also transacted in the following month (`fact_transaction` with `dim_date`). — [query](queries.sql#L94) · [result](#q5)

## Where the schema lives

The tables are the workbooks in [`../Data/`](../Data), one table per file. Load them as-is into any SQL engine (DuckDB, SQLite, SQL Server, PostgreSQL) so the questions can be answered without reshaping anything.

| Table | Columns |
| :--- | :--- |
| `dim_account_type` | `account_type_key`, `account_type` |
| `dim_branch` | `branch_key`, `branch_name`, `city`, `employees_count`, `open_date`, `branch_age` |
| `dim_channel` | `channel_key`, `channel` |
| `dim_customer` | `customer_key`, `full_name`, `gender`, `birth_date`, `city`, `job_title`, `segment`, `monthly_income`, `join_date`, `customer_age`, `customer_age_at_join`, `customer_tenure_year`, `age_band` |
| `dim_date` | `Date`, `year`, `quarter`, `month_number`, `month_name`, `day_number`, `day_name` |
| `dim_loan_status` | `loan_status_key`, `loan_status` |
| `dim_loan_type` | `loan_type_key`, `loan_type` |
| `dim_transaction_type` | `transaction_type_key`, `transaction_type`, `cash_flow` |
| `fact_account` | `account_key`, `customer_key`, `branch_key`, `account_type_key`, `open_date`, `account_balance`, `interest_rate`, `account_age` |
| `fact_loan` | `loan_key`, `customer_key`, `loan_type_key`, `loan_status_key`, `loan_amount`, `interest_rate`, `start_date`, `end_date`, `installment_value`, `loan_amount (bins)`, `loan_age_year`, `dti`, `principal_loan_amount`, `score_segment`, `score_loan_type`, `score_age`, `risk_score`, `risk_bucket`, `elapsed_pct`, `dti_band`, `max_total_at_43`, `excess_over_cap`, `start_year` |
| `fact_transaction` | `transaction_key`, `account_key`, `transaction_type_key`, `channel_key`, `transaction_date`, `amount` |

## Results

<a id="q1"></a>
### Q1. For each city, the top 3 customers by defaulted loan amount.

| city | rank_in_city | full_name | defaulted_loans | defaulted_amount |
| --- | --- | --- | --- | --- |
| Alexandria | 1 | Salma Heba | 1 | 162,703.00 |
| Alexandria | 2 | Ibrahim Khaled | 1 | 133,615.00 |
| Alexandria | 3 | Sara Heba | 1 | 132,120.00 |
| Assiut | 1 | Nour Mona | 1 | 391,684.00 |
| Assiut | 2 | Amr Ahmed | 1 | 317,584.00 |
| Assiut | 3 | Omar Amr | 1 | 164,513.00 |
| Cairo | 1 | Heba Amr | 1 | 625,354.00 |
| Cairo | 2 | Laila Salma | 1 | 190,762.00 |
| Cairo | 3 | Dina Dina | 1 | 138,922.00 |
| Giza | 1 | Youssef Mahmoud | 1 | 165,493.00 |
| Giza | 2 | Sara Mahmoud | 1 | 126,042.00 |
| Giza | 3 | Amr Mohamed | 1 | 121,758.00 |

_18 rows in total; first 12 shown. Run the query for the full result._

<a id="q2"></a>
### Q2. Default rate by month of origination and loan type, with the change against the previous month.

| month | loan_type | loans | defaulted_loans | default_rate_pct | change_vs_prev_month_pp | defaulted_amount | booked_amount |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2018-01 | Car | 3 | 0 | 0.00 |  | 0 | 1,783,003.00 |
| 2018-02 | Car | 3 | 0 | 0.00 | 0.00 | 0 | 704,934.00 |
| 2018-03 | Car | 4 | 0 | 0.00 | 0.00 | 0 | 1,112,516.00 |
| 2018-04 | Car | 2 | 0 | 0.00 | 0.00 | 0 | 814,933.00 |
| 2018-05 | Car | 3 | 0 | 0.00 | 0.00 | 0 | 364,410.00 |
| 2018-06 | Car | 5 | 0 | 0.00 | 0.00 | 0 | 1,092,989.00 |
| 2018-07 | Car | 2 | 0 | 0.00 | 0.00 | 0 | 220,343.00 |
| 2018-08 | Car | 2 | 0 | 0.00 | 0.00 | 0 | 284,023.00 |
| 2018-09 | Car | 2 | 0 | 0.00 | 0.00 | 0 | 2,698,299.00 |
| 2018-10 | Car | 5 | 0 | 0.00 | 0.00 | 0 | 6,130,747.00 |
| 2018-11 | Car | 3 | 0 | 0.00 | 0.00 | 0 | 1,662,264.00 |
| 2018-12 | Car | 2 | 0 | 0.00 | 0.00 | 0 | 557,383.00 |

_223 rows in total; first 12 shown. Run the query for the full result._

<a id="q3"></a>
### Q3. Age defaulted loans by days past end_date, as a share of that loan type's defaulted amount.

| loan_type | days_past_end_date | defaulted_loans | defaulted_amount | share_of_loan_type_pct |
| --- | --- | --- | --- | --- |
| Car | 90+ days | 2 | 163,317.00 | 9.52 |
| Car | not past end date | 8 | 1,551,547.00 | 90.48 |
| Mortgage | 90+ days | 9 | 1,457,458.00 | 40.04 |
| Mortgage | not past end date | 13 | 2,182,757.00 | 59.96 |
| Personal | 90+ days | 6 | 615,177.00 | 24.98 |
| Personal | not past end date | 12 | 1,847,152.00 | 75.02 |

<a id="q4"></a>
### Q4. Data-quality check: orphan loans and transactions, and loans whose end date precedes the start.

| check_name | rows_found |
| --- | --- |
| loans with an unknown customer_key | 0 |
| transactions with an account_key missing from fact_account | 0 |
| accounts with an unknown branch_key | 0 |
| loans with end_date before start_date | 0 |
| duplicate loan_key in fact_loan | 0 |

<a id="q5"></a>
### Q5. Month-by-month retention: customers active in a month who are also active the next month.

| month | active_customers | retained_next_month | retention_pct |
| --- | --- | --- | --- |
| 2024-01 | 291 | 89 | 30.60 |
| 2024-02 | 274 | 84 | 30.70 |
| 2024-03 | 290 | 85 | 29.30 |
| 2024-04 | 259 | 77 | 29.70 |
| 2024-05 | 263 | 75 | 28.50 |
| 2024-06 | 269 | 79 | 29.40 |
| 2024-07 | 301 | 89 | 29.60 |
| 2024-08 | 290 | 82 | 28.30 |
| 2024-09 | 280 | 83 | 29.60 |
| 2024-10 | 286 | 74 | 25.90 |
| 2024-11 | 263 | 82 | 31.20 |
| 2024-12 | 274 | 0 | 0.00 |

<a id="q6"></a>
### Q6. Book composition by loan type and status.

| loan_type | loan_status | loans | booked_amount | share_of_book_pct | avg_interest_rate |
| --- | --- | --- | --- | --- | --- |
| Car | Active | 134 | 67,201,985.00 | 28.31 | 0.14 |
| Car | Closed | 55 | 28,302,794.00 | 11.92 | 0.15 |
| Car | Defaulted | 10 | 1,714,864.00 | 0.72 | 0.13 |
| Mortgage | Active | 121 | 39,532,637.00 | 16.65 | 0.14 |
| Mortgage | Closed | 46 | 18,336,663.00 | 7.72 | 0.15 |
| Mortgage | Defaulted | 22 | 3,640,215.00 | 1.53 | 0.15 |
| Personal | Active | 136 | 50,125,130.00 | 21.11 | 0.14 |
| Personal | Closed | 58 | 26,086,937.00 | 10.99 | 0.15 |
| Personal | Defaulted | 18 | 2,462,329.00 | 1.04 | 0.15 |

<a id="q7"></a>
### Q7. Does the debt-to-income band predict default?

| dti_band | loans | defaulted_loans | default_rate_pct | avg_loan_amount |
| --- | --- | --- | --- | --- |
| 1: Under 36% | 525 | 49 | 9.33 | 227,548.00 |
| 2: 36-43% | 13 | 0 | 0.00 | 958,757.00 |
| 3: 43-50% | 10 | 1 | 10.00 | 1,181,427.00 |
| 4: Over 50% | 52 | 0 | 0.00 | 1,801,205.00 |

<a id="q8"></a>
### Q8. Risk-bucket calibration: does the assigned risk bucket match realised defaults?

| risk_bucket | loans | defaulted_loans | default_rate_pct | avg_risk_score | avg_loan_amount |
| --- | --- | --- | --- | --- | --- |
| 1- Low | 147 | 5 | 3.40 | 4.62 | 856,626.00 |
| 2- Medium | 325 | 25 | 7.69 | 6.54 | 287,930.00 |
| 3- High | 128 | 20 | 15.63 | 8.20 | 139,862.00 |

<a id="q9"></a>
### Q9. Branch performance: deposits, lending and default rate per branch.

| branch_name | city | employees_count | accounts | total_balance | loans | booked_amount | default_rate_pct |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Branch_4 | Cairo | 17 | 73 | 14,527,126.00 | 42 | 10,705,738.00 | 19.05 |
| Branch_7 | Tanta | 13 | 61 | 18,381,808.00 | 33 | 18,125,603.00 | 18.18 |
| Branch_15 | Alexandria | 28 | 59 | 12,551,527.00 | 23 | 11,709,788.00 | 17.39 |
| Branch_12 | Giza | 25 | 41 | 8,811,216.00 | 21 | 4,603,216.00 | 14.29 |
| Branch_14 | Mansoura | 18 | 62 | 18,017,938.00 | 22 | 10,129,248.00 | 13.64 |
| Branch_16 | Cairo | 41 | 56 | 8,919,739.00 | 29 | 12,954,245.00 | 10.34 |
| Branch_10 | Cairo | 22 | 69 | 10,715,351.00 | 33 | 9,914,320.00 | 9.09 |
| Branch_2 | Assiut | 29 | 67 | 20,493,127.00 | 36 | 10,275,311.00 | 8.33 |
| Branch_17 | Cairo | 36 | 57 | 7,252,568.00 | 24 | 7,183,845.00 | 8.33 |
| Branch_18 | Tanta | 30 | 52 | 8,732,863.00 | 24 | 7,108,821.00 | 8.33 |
| Branch_6 | Cairo | 25 | 61 | 13,322,211.00 | 29 | 10,170,567.00 | 6.90 |
| Branch_9 | Mansoura | 29 | 73 | 28,623,686.00 | 33 | 10,777,016.00 | 6.06 |

_20 rows in total; first 12 shown. Run the query for the full result._

<a id="q10"></a>
### Q10. Channel mix of transaction value, month by month.

| month | channel | transactions | amount | share_of_month_pct |
| --- | --- | --- | --- | --- |
| 2024-01 | Branch | 128 | 2,735,945.00 | 47.20 |
| 2024-01 | ATM | 122 | 2,067,669.00 | 35.70 |
| 2024-01 | Online | 105 | 992,038.00 | 17.10 |
| 2024-02 | Branch | 95 | 1,900,572.00 | 34.10 |
| 2024-02 | Online | 119 | 1,897,186.00 | 34.10 |
| 2024-02 | ATM | 104 | 1,773,968.00 | 31.80 |
| 2024-03 | ATM | 117 | 2,411,009.00 | 38.50 |
| 2024-03 | Online | 123 | 2,188,261.00 | 35.00 |
| 2024-03 | Branch | 108 | 1,655,163.00 | 26.50 |
| 2024-04 | ATM | 101 | 2,333,483.00 | 39.80 |
| 2024-04 | Online | 111 | 2,167,793.00 | 37.00 |
| 2024-04 | Branch | 94 | 1,357,002.00 | 23.20 |

_36 rows in total; first 12 shown. Run the query for the full result._

<a id="q11"></a>
### Q11. Ten largest customer exposures, lending plus deposits.

| full_name | city | segment | loans | loan_exposure | accounts | balance | total_exposure |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Omar Omar | Alexandria | VIP | 1 | 3,339,474.00 | 2 | 4,938,735.00 | 8,278,209.00 |
| Youssef Youssef | Mansoura | VIP | 1 | 3,837,837.00 | 2 | 4,306,517.00 | 8,144,354.00 |
| Mahmoud Omar | Alexandria | VIP | 1 | 3,666,936.00 | 2 | 4,265,103.00 | 7,932,039.00 |
| Ahmed Fatma | Tanta | VIP | 1 | 3,339,679.00 | 2 | 3,865,564.00 | 7,205,243.00 |
| Khaled Mohamed | Mansoura | VIP | 1 | 2,671,087.00 | 2 | 4,296,405.00 | 6,967,492.00 |
| Amr Mona | Cairo | VIP | 1 | 3,947,185.00 | 2 | 2,666,799.00 | 6,613,984.00 |
| Dina Amr | Cairo | VIP | 1 | 3,949,296.00 | 1 | 2,612,010.00 | 6,561,306.00 |
| Ahmed Ahmed | Giza | VIP | 1 | 3,641,108.00 | 1 | 2,475,046.00 | 6,116,154.00 |
| Mona Mostafa | Alexandria | VIP | 1 | 3,621,331.00 | 1 | 2,387,299.00 | 6,008,630.00 |
| Heba Mona | Mansoura | VIP | 1 | 3,473,823.00 | 1 | 2,430,517.00 | 5,904,340.00 |

<a id="q12"></a>
### Q12. Vintage analysis: default rate by origination year.

| start_year | loans | booked_amount | defaulted_loans | default_rate_pct |
| --- | --- | --- | --- | --- |
| 2,018 | 93 | 44,021,928.00 | 10 | 10.75 |
| 2,019 | 84 | 32,235,126.00 | 7 | 8.33 |
| 2,020 | 86 | 28,319,850.00 | 11 | 12.79 |
| 2,021 | 90 | 29,800,644.00 | 8 | 8.89 |
| 2,022 | 93 | 34,584,931.00 | 3 | 3.23 |
| 2,023 | 82 | 33,440,188.00 | 6 | 7.32 |
| 2,024 | 72 | 35,000,887.00 | 5 | 6.94 |

<a id="q13"></a>
### Q13. Dormant accounts: how much balance sits in accounts with no transactions.

| activity_status | accounts | total_balance | avg_balance |
| --- | --- | --- | --- |
| has transactions | 1,200 | 289,700,418.00 | 241,417.00 |
| no transactions | 43 | 9,715,009.00 | 225,930.00 |

<a id="q14"></a>
### Q14. Regulatory-style check: how many loans exceed the 43% total-debt cap, and by how much.

| loan_type | loans | loans_over_cap | over_cap_pct | excess_amount |
| --- | --- | --- | --- | --- |
| Car | 199 | 28 | 14.07 | 26,168,612.00 |
| Personal | 212 | 24 | 11.32 | 18,182,382.00 |
| Mortgage | 189 | 10 | 5.29 | 7,007,581.00 |

<a id="q15"></a>
### Q15. Monthly transaction value with the change against the previous month.

| month | transactions | amount | change_amount | change_pct |
| --- | --- | --- | --- | --- |
| 2024-01 | 355 | 5,795,652.00 |  |  |
| 2024-02 | 318 | 5,571,726.00 | -223,926.00 | -3.90 |
| 2024-03 | 348 | 6,254,433.00 | 682,707.00 | 12.30 |
| 2024-04 | 306 | 5,858,278.00 | -396,155.00 | -6.30 |
| 2024-05 | 309 | 5,946,736.00 | 88,458.00 | 1.50 |
| 2024-06 | 327 | 7,196,562.00 | 1,249,826.00 | 21.00 |
| 2024-07 | 371 | 5,862,577.00 | -1,333,985.00 | -18.50 |
| 2024-08 | 345 | 6,924,406.00 | 1,061,829.00 | 18.10 |
| 2024-09 | 320 | 5,576,318.00 | -1,348,088.00 | -19.50 |
| 2024-10 | 341 | 5,664,981.00 | 88,663.00 | 1.60 |
| 2024-11 | 330 | 7,658,915.00 | 1,993,934.00 | 35.20 |
| 2024-12 | 330 | 6,049,450.00 | -1,609,465.00 | -21.00 |
