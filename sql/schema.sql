-- QNB-Dashboard: schema
-- One table per workbook in ../Data/. Column names follow the workbooks exactly,
-- including "loan_amount (bins)"; dates are stored as ISO text (YYYY-MM-DD).
-- Dialect: SQLite (also valid on PostgreSQL/DuckDB with the quoted identifiers kept).

CREATE TABLE IF NOT EXISTS dim_account_type (
    account_type_key INTEGER PRIMARY KEY,
    account_type     TEXT
);

CREATE TABLE IF NOT EXISTS dim_branch (
    branch_key      INTEGER PRIMARY KEY,
    branch_name     TEXT,
    city            TEXT,
    employees_count INTEGER,
    open_date       TEXT,
    branch_age      INTEGER
);

CREATE TABLE IF NOT EXISTS dim_channel (
    channel_key INTEGER PRIMARY KEY,
    channel     TEXT
);

CREATE TABLE IF NOT EXISTS dim_customer (
    customer_key         INTEGER PRIMARY KEY,
    full_name            TEXT,
    gender               TEXT,
    birth_date           TEXT,
    city                 TEXT,
    job_title            TEXT,
    segment              TEXT,
    monthly_income       REAL,
    join_date            TEXT,
    customer_age         INTEGER,
    customer_age_at_join INTEGER,
    customer_tenure_year REAL,
    age_band             TEXT
);

CREATE TABLE IF NOT EXISTS dim_date (
    "Date"       TEXT PRIMARY KEY,
    year         INTEGER,
    quarter      INTEGER,
    month_number INTEGER,
    month_name   TEXT,
    day_number   INTEGER,
    day_name     TEXT
);

CREATE TABLE IF NOT EXISTS dim_loan_status (
    loan_status_key INTEGER PRIMARY KEY,
    loan_status     TEXT
);

CREATE TABLE IF NOT EXISTS dim_loan_type (
    loan_type_key INTEGER PRIMARY KEY,
    loan_type     TEXT
);

CREATE TABLE IF NOT EXISTS dim_transaction_type (
    transaction_type_key INTEGER PRIMARY KEY,
    transaction_type     TEXT,
    cash_flow            TEXT
);

CREATE TABLE IF NOT EXISTS fact_account (
    account_key      INTEGER PRIMARY KEY,
    customer_key     INTEGER REFERENCES dim_customer(customer_key),
    branch_key       INTEGER REFERENCES dim_branch(branch_key),
    account_type_key INTEGER REFERENCES dim_account_type(account_type_key),
    open_date        TEXT,
    account_balance  REAL,
    interest_rate    REAL,
    account_age      INTEGER
);

CREATE TABLE IF NOT EXISTS fact_loan (
    loan_key              INTEGER PRIMARY KEY,
    customer_key          INTEGER REFERENCES dim_customer(customer_key),
    loan_type_key         INTEGER REFERENCES dim_loan_type(loan_type_key),
    loan_status_key       INTEGER REFERENCES dim_loan_status(loan_status_key),
    loan_amount           REAL,
    interest_rate         REAL,
    start_date            TEXT,
    end_date              TEXT,
    installment_value     REAL,
    "loan_amount (bins)"  TEXT,
    loan_age_year         REAL,
    dti                   REAL,
    principal_loan_amount REAL,
    score_segment         TEXT,
    score_loan_type       TEXT,
    score_age             INTEGER,
    risk_score            INTEGER,
    risk_bucket           TEXT,
    elapsed_pct           REAL,
    dti_band              TEXT,
    max_total_at_43       REAL,
    excess_over_cap       REAL,
    start_year            INTEGER
);

CREATE TABLE IF NOT EXISTS fact_transaction (
    transaction_key      INTEGER PRIMARY KEY,
    account_key          INTEGER REFERENCES fact_account(account_key),
    transaction_type_key INTEGER REFERENCES dim_transaction_type(transaction_type_key),
    channel_key          INTEGER REFERENCES dim_channel(channel_key),
    transaction_date     TEXT,
    amount               REAL
);
