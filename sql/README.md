# SQL practice: QNB-Dashboard

Status: **not written yet.** This folder holds the SQL side of the project: one query per question below, run against the same schema the Power BI report uses.

## Checklist

- [ ] **Q1.** For each city, rank customers by total loan amount on loans marked Defaulted and return the top 3 per city (`ROW_NUMBER` over `fact_loan` joined to `dim_customer` and `dim_loan_status`; `fact_loan` has no `branch_key`, so city is the geographic level it supports).
- [ ] **Q2.** Default rate by month and loan type, with the change against the previous month (`LAG`), using `fact_loan.start_date`, `dim_loan_type` and `dim_loan_status`.
- [ ] **Q3.** Age defaulted loans by days past `end_date` into 0-30, 31-60, 61-90 and 90+ day buckets per loan type, and show each bucket's share of that loan type's defaulted amount.
- [ ] **Q4.** Data-quality check: rows in `fact_loan` whose `customer_key` has no match in `dim_customer`, and `fact_transaction` rows whose `account_key` has no match in `fact_account`.
- [ ] **Q5.** Month-by-month retention: the share of customers who transacted in a month and also transacted in the following month (`fact_transaction` with `dim_date`).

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

## Conventions for the queries

- One query per question, numbered to match this checklist.
- Each query starts with a comment naming the question and what the result should show.
- Join the fact tables to the dimensions on their `*_key` columns; do not hard-code dimension values.
- Include at least one query that checks data quality (a fact row with no matching dimension row), not only reporting queries.
