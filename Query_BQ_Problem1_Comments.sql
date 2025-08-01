-- BigQuery SQL: Account Monthly Balances from Jan to Dec 2020 using time and in_or_out logic

-- Step 1: Aggregate all completed non-PIX incoming transfers by account and month
WITH transfer_in_monthly AS (
  SELECT
    t_in.account_id,
    EXTRACT(YEAR FROM dt.action_timestamp) AS year,
    EXTRACT(MONTH FROM dt.action_timestamp) AS month,
    SUM(t_in.amount) AS total_transfer_in
  FROM case_nubank.transfer_in t_in
  JOIN case_nubank.time dt ON t_in.transaction_requested_at = dt.time_id
  WHERE t_in.status = 'completed'
    AND EXTRACT(YEAR FROM dt.action_timestamp) = 2020
  GROUP BY t_in.account_id, year, month
),

-- Step 2: Aggregate all completed non-PIX outgoing transfers by account and month
transfer_out_monthly AS (
  SELECT
    t_out.account_id,
    EXTRACT(YEAR FROM dt.action_timestamp) AS year,
    EXTRACT(MONTH FROM dt.action_timestamp) AS month,
    SUM(t_out.amount) AS total_transfer_out
  FROM case_nubank.transfer_out t_out
  JOIN case_nubank.time dt ON t_out.transaction_requested_at = dt.time_id
  WHERE t_out.status = 'completed'
    AND EXTRACT(YEAR FROM dt.action_timestamp) = 2020
  GROUP BY t_out.account_id, year, month
),

-- Step 3: Aggregate all completed PIX incoming transfers by account and month
pix_in_monthly AS (
  SELECT
    p_in.account_id,
    EXTRACT(YEAR FROM dt.action_timestamp) AS year,
    EXTRACT(MONTH FROM dt.action_timestamp) AS month,
    SUM(p_in.pix_amount) AS total_pix_in
  FROM case_nubank.pix_movements p_in
  JOIN case_nubank.time dt ON p_in.pix_requested_at = dt.time_id
  WHERE p_in.status = 'completed'
    AND p_in.in_or_out = 'pix_in'
    AND EXTRACT(YEAR FROM dt.action_timestamp) = 2020
  GROUP BY p_in.account_id, year, month
),

-- Step 4: Aggregate all completed PIX outgoing transfers by account and month
pix_out_monthly AS (
  SELECT
    p_out.account_id,
    EXTRACT(YEAR FROM dt.action_timestamp) AS year,
    EXTRACT(MONTH FROM dt.action_timestamp) AS month,
    SUM(p_out.pix_amount) AS total_pix_out
  FROM case_nubank.pix_movements p_out
  JOIN case_nubank.time dt ON p_out.pix_requested_at = dt.time_id
  WHERE p_out.status = 'completed'
    AND p_out.in_or_out = 'pix_out'
    AND EXTRACT(YEAR FROM dt.action_timestamp) = 2020
  GROUP BY p_out.account_id, year, month
),

-- Step 5: Combine all types of transfers (PIX and non-PIX) into a single table
-- This ensures we have a complete view of money flowing in and out of each account per month
combined_movements AS (
  SELECT
    account_id,
    year,
    month,
    COALESCE(total_transfer_in, 0) + COALESCE(total_pix_in, 0) AS total_in, --We sum all the inflows for each account, grouped by month and year.
    COALESCE(total_transfer_out, 0) + COALESCE(total_pix_out, 0) AS total_out --We sum all the outflows for each account, grouped by month and year.
  FROM transfer_in_monthly
  FULL OUTER JOIN transfer_out_monthly USING (account_id, year, month)
  FULL OUTER JOIN pix_in_monthly USING (account_id, year, month)
  FULL OUTER JOIN pix_out_monthly USING (account_id, year, month)
),

-- Step 6: Calculate the monthly balance for each account
-- This is done by taking the cumulative sum of (inflows - outflows) over time
monthly_balance AS (
  SELECT
    account_id,
    year,
    month,
    ROUND(total_in, 2) AS total_in,
    ROUND(total_out, 2) AS total_out,
-- Calculates the cumulative monthly balance for each account (Account Monthly Balance).
-- For every month, it adds the net movement (inflows minus outflows) from the beginning of the year up to the current month.
-- This represents the amount of money the customer had in their account at the end of each month.
-- The OVER clause ensures the running total is computed in chronological order per account.
-- The result is rounded to two decimal places to reflect standard financial precision.
    ROUND(SUM(total_in - total_out) OVER (
      PARTITION BY account_id
      ORDER BY year, month
      ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ), 2) AS account_monthly_balance
  FROM combined_movements
)

-- Final Output: Return the monthly balance for each account, ordered by account and date
SELECT * FROM monthly_balance
--In Case you want to check the result about a specific account_id, use this condition 'WHERE' and input the ID.
--WHERE account_id = 623509224135263 
ORDER BY account_id, year, month;