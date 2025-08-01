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

combined_movements AS (
  SELECT
    account_id,
    year,
    month,
    COALESCE(total_transfer_in, 0) + COALESCE(total_pix_in, 0) AS total_in, 
    COALESCE(total_transfer_out, 0) + COALESCE(total_pix_out, 0) AS total_out
  FROM transfer_in_monthly
  FULL OUTER JOIN transfer_out_monthly USING (account_id, year, month)
  FULL OUTER JOIN pix_in_monthly USING (account_id, year, month)
  FULL OUTER JOIN pix_out_monthly USING (account_id, year, month)
),


monthly_balance AS (
  SELECT
    account_id,
    year,
    month,
    ROUND(total_in, 2) AS total_in,
    ROUND(total_out, 2) AS total_out,
    ROUND(SUM(total_in - total_out) OVER (
      PARTITION BY account_id
      ORDER BY year, month
      ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ), 2) AS account_monthly_balance
  FROM combined_movements
)

SELECT * FROM monthly_balance
--WHERE account_id = 623509224135263 
ORDER BY account_id, year, month;