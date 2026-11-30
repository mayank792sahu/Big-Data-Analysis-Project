-- Same aggregation on either format. Run with: hive --hivevar source=trades (or trades_orc)
USE crypto;
SET mapreduce.job.reduces=2;
DROP TABLE IF EXISTS fmt_${hivevar:source};
CREATE TABLE fmt_${hivevar:source} AS
SELECT symbol,
       (trade_time DIV 60000000) * 60000000 AS open_time,
       MAX(price) AS high_price,
       MIN(price) AS low_price,
       SUM(qty)   AS volume,
       COUNT(*)   AS trade_count
FROM ${hivevar:source}
GROUP BY symbol, (trade_time DIV 60000000) * 60000000;

SET hive.cli.print.header=true;
-- Expected for both formats: 20160 minutes and 52025719 trades.
SELECT COUNT(*) AS minutes, SUM(trade_count) AS trades FROM fmt_${hivevar:source};
