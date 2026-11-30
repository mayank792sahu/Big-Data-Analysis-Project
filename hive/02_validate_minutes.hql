-- Rebuild 1-minute summaries from raw trades and compare with Binance's own klines.
USE crypto;
SET hive.cli.print.header=true;

DROP TABLE IF EXISTS minute_summary;
CREATE TABLE minute_summary STORED AS ORC AS
SELECT symbol,
       (trade_time DIV 60000000) * 60000000 AS open_time,
       MAX(price) AS high_price,
       MIN(price) AS low_price,
       SUM(qty)   AS volume,
       COUNT(*)   AS trade_count
FROM trades
GROUP BY symbol, (trade_time DIV 60000000) * 60000000;

-- Every mismatch column should be 0. Volume uses a tolerance because of
-- floating-point rounding when adding many small quantities.
SELECT COALESCE(m.symbol, k.symbol) AS symbol,
       COUNT(*) AS minutes_checked,
       SUM(IF(m.open_time IS NULL OR k.open_time IS NULL, 1, 0)) AS missing_minutes,
       SUM(IF(m.trade_count <> k.trade_count, 1, 0)) AS count_mismatch,
       SUM(IF(ABS(m.high_price - k.high_price) > 0.000001, 1, 0)) AS high_mismatch,
       SUM(IF(ABS(m.low_price - k.low_price) > 0.000001, 1, 0)) AS low_mismatch,
       SUM(IF(ABS(m.volume - k.volume) > 0.0001, 1, 0)) AS volume_mismatch
FROM minute_summary m
FULL OUTER JOIN klines k
  ON m.symbol = k.symbol AND m.open_time = k.open_time
GROUP BY COALESCE(m.symbol, k.symbol);
