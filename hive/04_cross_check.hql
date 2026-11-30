-- Check that Pig, MapReduce and Spark produced the same results as Hive.
USE crypto;
SET hive.cli.print.header=true;

DROP TABLE IF EXISTS out_pig;
DROP TABLE IF EXISTS out_mr;
DROP TABLE IF EXISTS out_spark;

CREATE EXTERNAL TABLE out_pig (symbol STRING, open_time BIGINT, high_price DOUBLE,
  low_price DOUBLE, volume DOUBLE, trade_count BIGINT)
ROW FORMAT DELIMITED FIELDS TERMINATED BY ',' LOCATION '/user/cloudera/crypto/out/pig';

CREATE EXTERNAL TABLE out_mr LIKE out_pig LOCATION '/user/cloudera/crypto/out/mapreduce';
CREATE EXTERNAL TABLE out_spark LIKE out_pig LOCATION '/user/cloudera/crypto/out/spark';

-- Expected: rows = 20160 and mismatches = 0 for every tool.
SELECT t.tool,
       COUNT(*) AS rows_compared,
       SUM(IF(h.symbol IS NULL
              OR t.trade_count <> h.trade_count
              OR ABS(t.high_price - h.high_price) > 0.000001
              OR ABS(t.low_price - h.low_price) > 0.000001
              OR ABS(t.volume - h.volume) > 0.0001, 1, 0)) AS mismatches
FROM (
  SELECT 'pig' AS tool, p.* FROM out_pig p
  UNION ALL
  SELECT 'mapreduce' AS tool, m.* FROM out_mr m
  UNION ALL
  SELECT 'spark' AS tool, s.* FROM out_spark s
) t
LEFT OUTER JOIN out_hive h ON t.symbol = h.symbol AND t.open_time = h.open_time
GROUP BY t.tool;
