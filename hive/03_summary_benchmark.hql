-- Per-minute summary, written as CSV. Same task as the Pig, MapReduce and Spark jobs.
USE crypto;
DROP TABLE IF EXISTS out_hive;
CREATE TABLE out_hive
ROW FORMAT DELIMITED FIELDS TERMINATED BY ','
STORED AS TEXTFILE
LOCATION '/user/cloudera/crypto/out/hive'
AS
SELECT symbol,
       (trade_time DIV 60000000) * 60000000 AS open_time,
       MAX(price) AS high_price,
       MIN(price) AS low_price,
       SUM(qty)   AS volume,
       COUNT(*)   AS trade_count
FROM trades
GROUP BY symbol, (trade_time DIV 60000000) * 60000000;
