/* Comparing purchases against transaction for quality checks and deduplication */
SELECT
  COUNT(*)                                 AS purchase_events,
  COUNT(DISTINCT ecommerce.transaction_id) AS unique_transaction_ids,
  COUNT(*) - COUNT(DISTINCT ecommerce.transaction_id) AS extra_events,
  COUNTIF(ecommerce.transaction_id IS NULL) AS null_ids
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  AND event_name = 'purchase';

 /* Detecting Duplication using transaction id */
 SELECT
  ecommerce.transaction_id,
  COUNT(*) AS times_logged
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  AND event_name = 'purchase'
GROUP BY ecommerce.transaction_id
HAVING COUNT(*) > 1
ORDER BY times_logged DESC
LIMIT 10;

 /* Examining repeated columns to confirm duplicate purchase */
SELECT
  ecommerce.transaction_id,
  user_pseudo_id,
  TIMESTAMP_MICROS(event_timestamp) AS event_time,
  ecommerce.purchase_revenue
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  AND event_name = 'purchase'
  AND ecommerce.transaction_id = '119233'
ORDER BY event_time; 

 /* Checking every repeated real ID as a true duplicate (same device and revenue)*/
 WITH purchases AS (
  SELECT
    event_timestamp,
    ecommerce.purchase_revenue AS revenue,
    CASE
      WHEN ecommerce.transaction_id IS NULL
        OR ecommerce.transaction_id = '(not set)'
      THEN CONCAT(
        'noid|', user_pseudo_id,
        '|', IFNULL(CAST(ecommerce.purchase_revenue AS STRING), 'na'),
        '|', FORMAT_TIMESTAMP('%Y-%m-%d %H:%M', TIMESTAMP_MICROS(event_timestamp))
      )
      ELSE ecommerce.transaction_id
    END AS order_key
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name = 'purchase'
),
numbered AS (
  SELECT
    *,
    ROW_NUMBER() OVER (PARTITION BY order_key ORDER BY event_timestamp) AS rn
  FROM purchases
)
SELECT
  COUNT(*)                               AS purchase_rows_before,
  COUNTIF(rn = 1)                        AS orders_after,
  ROUND(SUM(revenue), 2)                 AS revenue_before_usd,
  ROUND(SUM(IF(rn = 1, revenue, 0)), 2)  AS revenue_after_usd,
  ROUND(SUM(revenue) - SUM(IF(rn = 1, revenue, 0)), 2) AS revenue_removed_usd
FROM numbered;

/* Checking order and purchases before and after deduplication*/
WITH purchases AS (
  SELECT
    event_timestamp,
    ecommerce.purchase_revenue AS revenue,
    CASE
      WHEN ecommerce.transaction_id IS NULL
        OR ecommerce.transaction_id = '(not set)'
      THEN CONCAT(
        'noid|', user_pseudo_id,
        '|', IFNULL(CAST(ecommerce.purchase_revenue AS STRING), 'na'),
        '|', FORMAT_TIMESTAMP('%Y-%m-%d %H:%M', TIMESTAMP_MICROS(event_timestamp))
      )
      ELSE ecommerce.transaction_id
    END AS order_key
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name = 'purchase'
),
numbered AS (
  SELECT
    *,
    ROW_NUMBER() OVER (PARTITION BY order_key ORDER BY event_timestamp) AS rn
  FROM purchases
)
SELECT
  COUNT(*)                               AS purchase_rows_before,
  COUNTIF(rn = 1)                        AS orders_after,
  ROUND(SUM(revenue), 2)                 AS revenue_before_usd,
  ROUND(SUM(IF(rn = 1, revenue, 0)), 2)  AS revenue_after_usd,
  ROUND(SUM(revenue) - SUM(IF(rn = 1, revenue, 0)), 2) AS revenue_removed_usd
FROM numbered;