-- Batch spike detection. A minute is a spike if its volume or price range is more than
-- 3 standard deviations above the mean of the previous 60 minutes of the same coin.
USE crypto;
SET hive.cli.print.header=true;

DROP TABLE IF EXISTS spikes;
CREATE TABLE spikes STORED AS TEXTFILE AS
SELECT symbol, open_time, volume, range_pct,
       IF(volume > v_mean + 3 * SQRT(IF(v_sq - v_mean * v_mean > 0, v_sq - v_mean * v_mean, 0.0)), 1, 0) AS volume_spike,
       IF(range_pct > r_mean + 3 * SQRT(IF(r_sq - r_mean * r_mean > 0, r_sq - r_mean * r_mean, 0.0)), 1, 0) AS price_spike
FROM (
  SELECT symbol, open_time, volume, range_pct,
         COUNT(*)                  OVER w AS history,
         AVG(volume)               OVER w AS v_mean,
         AVG(volume * volume)      OVER w AS v_sq,
         AVG(range_pct)            OVER w AS r_mean,
         AVG(range_pct * range_pct) OVER w AS r_sq
  FROM (
    SELECT symbol, open_time, volume,
           (high_price - low_price) / low_price * 100 AS range_pct
    FROM out_hive
  ) m
  WINDOW w AS (PARTITION BY symbol ORDER BY open_time ROWS BETWEEN 60 PRECEDING AND 1 PRECEDING)
) s
WHERE history = 60;

SELECT symbol,
       COUNT(*) AS minutes_tested,
       SUM(volume_spike) AS volume_spikes,
       SUM(price_spike) AS price_spikes,
       SUM(IF(volume_spike = 1 AND price_spike = 1, 1, 0)) AS both_together
FROM spikes
GROUP BY symbol;

-- Ten largest price spikes
SELECT symbol, FROM_UNIXTIME(open_time DIV 1000000) AS minute_start,
       ROUND(volume, 2) AS volume, ROUND(range_pct, 3) AS range_pct, volume_spike
FROM spikes
WHERE price_spike = 1
ORDER BY range_pct DESC
LIMIT 10;
