-- QNB-Dashboard: analyst queries
-- ============================================================
-- Dialect: SQLite 3 (window functions, CTEs). The dataset is a snapshot
-- dated 2024-12-31, which Q3 uses as its "as of" date for loan ageing.
-- Load the workbooks and run everything with:
--   python3 sql/run_queries.py

-- Q1. For each city, the top 3 customers by defaulted loan amount.
WITH defaulted AS (
    SELECT c.city,
           c.full_name,
           COUNT(*) AS defaulted_loans,
           SUM(l.loan_amount) AS defaulted_amount
    FROM fact_loan l
    JOIN dim_customer    c ON c.customer_key    = l.customer_key
    JOIN dim_loan_status s ON s.loan_status_key = l.loan_status_key
    WHERE s.loan_status = 'Defaulted'
    GROUP BY c.city, c.full_name
), ranked AS (
    SELECT city, full_name, defaulted_loans, defaulted_amount,
           ROW_NUMBER() OVER (PARTITION BY city ORDER BY defaulted_amount DESC) AS rn
    FROM defaulted
)
SELECT city, rn AS rank_in_city, full_name, defaulted_loans, defaulted_amount
FROM ranked
WHERE rn <= 3
ORDER BY city, rn;

-- Q2. Default rate by month of origination and loan type, with the change against the previous month.
WITH monthly AS (
    SELECT substr(l.start_date, 1, 7) AS month,
           t.loan_type,
           COUNT(*) AS loans,
           SUM(CASE WHEN s.loan_status = 'Defaulted' THEN 1 ELSE 0 END) AS defaulted_loans,
           SUM(CASE WHEN s.loan_status = 'Defaulted' THEN l.loan_amount ELSE 0 END) AS defaulted_amount,
           SUM(l.loan_amount) AS booked_amount
    FROM fact_loan l
    JOIN dim_loan_type   t ON t.loan_type_key   = l.loan_type_key
    JOIN dim_loan_status s ON s.loan_status_key = l.loan_status_key
    GROUP BY 1, 2
), with_rate AS (
    SELECT month, loan_type, loans, defaulted_loans, defaulted_amount, booked_amount,
           ROUND(100.0 * defaulted_loans / loans, 2) AS default_rate_pct,
           ROUND(100.0 * LAG(defaulted_loans) OVER (PARTITION BY loan_type ORDER BY month)
                 / NULLIF(LAG(loans) OVER (PARTITION BY loan_type ORDER BY month), 0), 2) AS prev_rate_pct
    FROM monthly
)
SELECT month, loan_type, loans, defaulted_loans, default_rate_pct,
       ROUND(default_rate_pct - prev_rate_pct, 2) AS change_vs_prev_month_pp,
       defaulted_amount, booked_amount
FROM with_rate
ORDER BY loan_type, month;

-- Q3. Age defaulted loans by days past end_date, as a share of that loan type's defaulted amount.
--     "As of" 2024-12-31, the snapshot date of the dataset.
WITH as_of AS (SELECT DATE('2024-12-31') AS snapshot)
SELECT t.loan_type,
       CASE WHEN julianday(a.snapshot) - julianday(l.end_date) <= 0 THEN 'not past end date'
            WHEN julianday(a.snapshot) - julianday(l.end_date) <= 30 THEN '0-30 days'
            WHEN julianday(a.snapshot) - julianday(l.end_date) <= 60 THEN '31-60 days'
            WHEN julianday(a.snapshot) - julianday(l.end_date) <= 90 THEN '61-90 days'
            ELSE '90+ days' END AS days_past_end_date,
       COUNT(*) AS defaulted_loans,
       SUM(l.loan_amount) AS defaulted_amount,
       ROUND(100.0 * SUM(l.loan_amount)
             / SUM(SUM(l.loan_amount)) OVER (PARTITION BY t.loan_type), 2) AS share_of_loan_type_pct
FROM fact_loan l
JOIN dim_loan_type   t ON t.loan_type_key   = l.loan_type_key
JOIN dim_loan_status s ON s.loan_status_key = l.loan_status_key
CROSS JOIN as_of a
WHERE s.loan_status = 'Defaulted'
GROUP BY t.loan_type, days_past_end_date
ORDER BY t.loan_type, days_past_end_date;

-- Q4. Data-quality check: orphan loans and transactions, and loans whose end date precedes the start.
SELECT 'loans with an unknown customer_key' AS check_name, COUNT(*) AS rows_found
FROM fact_loan l LEFT JOIN dim_customer c ON c.customer_key = l.customer_key
WHERE c.customer_key IS NULL
UNION ALL
SELECT 'transactions with an account_key missing from fact_account', COUNT(*)
FROM fact_transaction t LEFT JOIN fact_account a ON a.account_key = t.account_key
WHERE a.account_key IS NULL
UNION ALL
SELECT 'accounts with an unknown branch_key', COUNT(*)
FROM fact_account a LEFT JOIN dim_branch b ON b.branch_key = a.branch_key
WHERE b.branch_key IS NULL
UNION ALL
SELECT 'loans with end_date before start_date', COUNT(*)
FROM fact_loan WHERE end_date < start_date
UNION ALL
SELECT 'duplicate loan_key in fact_loan', COUNT(*)
FROM (SELECT loan_key FROM fact_loan GROUP BY loan_key HAVING COUNT(*) > 1);

-- Q5. Month-by-month retention: customers active in a month who are also active the next month.
WITH activity AS (
    SELECT DISTINCT substr(t.transaction_date, 1, 7) AS month, a.customer_key
    FROM fact_transaction t
    JOIN fact_account a ON a.account_key = t.account_key
), with_next AS (
    SELECT month, customer_key,
           LEAD(month) OVER (PARTITION BY customer_key ORDER BY month) AS next_month
    FROM activity
)
SELECT month,
       COUNT(*) AS active_customers,
       SUM(CASE WHEN next_month = strftime('%Y-%m', date(month || '-01', '+1 month'))
                THEN 1 ELSE 0 END) AS retained_next_month,
       ROUND(100.0 * SUM(CASE WHEN next_month = strftime('%Y-%m', date(month || '-01', '+1 month'))
                              THEN 1 ELSE 0 END) / COUNT(*), 1) AS retention_pct
FROM with_next
GROUP BY month
ORDER BY month;

-- Q6. Book composition by loan type and status.
SELECT t.loan_type, s.loan_status,
       COUNT(*) AS loans,
       ROUND(SUM(l.loan_amount), 0) AS booked_amount,
       ROUND(100.0 * SUM(l.loan_amount) / (SELECT SUM(loan_amount) FROM fact_loan), 2) AS share_of_book_pct,
       ROUND(AVG(l.interest_rate), 2) AS avg_interest_rate
FROM fact_loan l
JOIN dim_loan_type   t ON t.loan_type_key   = l.loan_type_key
JOIN dim_loan_status s ON s.loan_status_key = l.loan_status_key
GROUP BY 1, 2
ORDER BY t.loan_type, s.loan_status;

-- Q7. Does the debt-to-income band predict default?
SELECT l.dti_band,
       COUNT(*) AS loans,
       SUM(CASE WHEN s.loan_status = 'Defaulted' THEN 1 ELSE 0 END) AS defaulted_loans,
       ROUND(100.0 * SUM(CASE WHEN s.loan_status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*), 2) AS default_rate_pct,
       ROUND(AVG(l.loan_amount), 0) AS avg_loan_amount
FROM fact_loan l
JOIN dim_loan_status s ON s.loan_status_key = l.loan_status_key
GROUP BY l.dti_band
ORDER BY l.dti_band;

-- Q8. Risk-bucket calibration: does the assigned risk bucket match realised defaults?
SELECT l.risk_bucket,
       COUNT(*) AS loans,
       SUM(CASE WHEN s.loan_status = 'Defaulted' THEN 1 ELSE 0 END) AS defaulted_loans,
       ROUND(100.0 * SUM(CASE WHEN s.loan_status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*), 2) AS default_rate_pct,
       ROUND(AVG(l.risk_score), 2) AS avg_risk_score,
       ROUND(AVG(l.loan_amount), 0) AS avg_loan_amount
FROM fact_loan l
JOIN dim_loan_status s ON s.loan_status_key = l.loan_status_key
GROUP BY l.risk_bucket
ORDER BY l.risk_bucket;

-- Q9. Branch performance: deposits, lending and default rate per branch.
WITH cust_branch AS (
    SELECT customer_key, MIN(branch_key) AS branch_key FROM fact_account GROUP BY customer_key
), branch_accounts AS (
    SELECT branch_key, COUNT(*) AS accounts, SUM(account_balance) AS total_balance
    FROM fact_account GROUP BY branch_key
), branch_loans AS (
    SELECT cb.branch_key,
           COUNT(*) AS loans,
           SUM(l.loan_amount) AS booked_amount,
           SUM(CASE WHEN s.loan_status = 'Defaulted' THEN 1 ELSE 0 END) AS defaulted_loans
    FROM fact_loan l
    JOIN dim_loan_status s ON s.loan_status_key = l.loan_status_key
    JOIN cust_branch cb ON cb.customer_key = l.customer_key
    GROUP BY cb.branch_key
)
SELECT b.branch_name, b.city, b.employees_count,
       COALESCE(ba.accounts, 0) AS accounts,
       ROUND(COALESCE(ba.total_balance, 0), 0) AS total_balance,
       COALESCE(bl.loans, 0) AS loans,
       ROUND(COALESCE(bl.booked_amount, 0), 0) AS booked_amount,
       ROUND(100.0 * bl.defaulted_loans / NULLIF(bl.loans, 0), 2) AS default_rate_pct
FROM dim_branch b
LEFT JOIN branch_accounts ba ON ba.branch_key = b.branch_key
LEFT JOIN branch_loans    bl ON bl.branch_key = b.branch_key
ORDER BY default_rate_pct DESC;

-- Q10. Channel mix of transaction value, month by month.
WITH monthly AS (
    SELECT substr(t.transaction_date, 1, 7) AS month,
           c.channel,
           COUNT(*) AS transactions,
           SUM(t.amount) AS amount
    FROM fact_transaction t
    JOIN dim_channel c ON c.channel_key = t.channel_key
    GROUP BY 1, 2
)
SELECT month, channel, transactions, ROUND(amount, 0) AS amount,
       ROUND(100.0 * amount / SUM(amount) OVER (PARTITION BY month), 1) AS share_of_month_pct
FROM monthly
ORDER BY month, amount DESC;

-- Q11. Ten largest customer exposures, lending plus deposits.
WITH loans AS (
    SELECT customer_key, COUNT(*) AS loans, SUM(loan_amount) AS loan_exposure
    FROM fact_loan GROUP BY customer_key
), accounts AS (
    SELECT customer_key, COUNT(*) AS accounts, SUM(account_balance) AS balance
    FROM fact_account GROUP BY customer_key
)
SELECT c.full_name, c.city, c.segment,
       COALESCE(loans.loans, 0) AS loans,
       ROUND(COALESCE(loans.loan_exposure, 0), 0) AS loan_exposure,
       COALESCE(accounts.accounts, 0) AS accounts,
       ROUND(COALESCE(accounts.balance, 0), 0) AS balance,
       ROUND(COALESCE(loans.loan_exposure, 0) + COALESCE(accounts.balance, 0), 0) AS total_exposure
FROM dim_customer c
LEFT JOIN loans    ON loans.customer_key    = c.customer_key
LEFT JOIN accounts ON accounts.customer_key = c.customer_key
ORDER BY total_exposure DESC
LIMIT 10;

-- Q12. Vintage analysis: default rate by origination year.
SELECT l.start_year,
       COUNT(*) AS loans,
       ROUND(SUM(l.loan_amount), 0) AS booked_amount,
       SUM(CASE WHEN s.loan_status = 'Defaulted' THEN 1 ELSE 0 END) AS defaulted_loans,
       ROUND(100.0 * SUM(CASE WHEN s.loan_status = 'Defaulted' THEN 1 ELSE 0 END) / COUNT(*), 2) AS default_rate_pct
FROM fact_loan l
JOIN dim_loan_status s ON s.loan_status_key = l.loan_status_key
GROUP BY l.start_year
ORDER BY l.start_year;

-- Q13. Dormant accounts: how much balance sits in accounts with no transactions.
WITH activity AS (
    SELECT account_key, COUNT(*) AS transactions, MAX(transaction_date) AS last_transaction
    FROM fact_transaction GROUP BY account_key
)
SELECT CASE WHEN activity.account_key IS NULL THEN 'no transactions' ELSE 'has transactions' END AS activity_status,
       COUNT(*) AS accounts,
       ROUND(SUM(a.account_balance), 0) AS total_balance,
       ROUND(AVG(a.account_balance), 0) AS avg_balance
FROM fact_account a
LEFT JOIN activity ON activity.account_key = a.account_key
GROUP BY 1;

-- Q14. Regulatory-style check: how many loans exceed the 43% total-debt cap, and by how much.
SELECT t.loan_type,
       COUNT(*) AS loans,
       SUM(CASE WHEN l.excess_over_cap > 0 THEN 1 ELSE 0 END) AS loans_over_cap,
       ROUND(100.0 * SUM(CASE WHEN l.excess_over_cap > 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS over_cap_pct,
       ROUND(SUM(CASE WHEN l.excess_over_cap > 0 THEN l.excess_over_cap ELSE 0 END), 0) AS excess_amount
FROM fact_loan l
JOIN dim_loan_type t ON t.loan_type_key = l.loan_type_key
GROUP BY t.loan_type
ORDER BY over_cap_pct DESC;

-- Q15. Monthly transaction value with the change against the previous month.
WITH monthly AS (
    SELECT substr(transaction_date, 1, 7) AS month,
           COUNT(*) AS transactions,
           SUM(amount) AS amount
    FROM fact_transaction
    GROUP BY 1
)
SELECT month, transactions, ROUND(amount, 0) AS amount,
       ROUND(amount - LAG(amount) OVER (ORDER BY month), 0) AS change_amount,
       ROUND(100.0 * (amount - LAG(amount) OVER (ORDER BY month))
             / NULLIF(LAG(amount) OVER (ORDER BY month), 0), 1) AS change_pct
FROM monthly
ORDER BY month;
