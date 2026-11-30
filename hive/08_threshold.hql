-- How the number of spikes changes with the threshold k (mean + k standard deviations).
-- The k = 3 row must match the results of 05_spikes.hql.
USE crypto;
SET hive.cli.print.header=true;

DROP TABLE IF EXISTS zscores;
CREATE TABLE zscores AS
SELECT symbol,
       (volume - v_mean) / SQRT(v_sq - v_mean * v_mean) AS volume_z,
       (range_pct - r_mean) / SQRT(r_sq - r_mean * r_mean) AS price_z
FROM (
  SELECT symbol, volume, range_pct,
         COUNT(*)                   OVER w AS history,
         AVG(volume)                OVER w AS v_mean,
         AVG(volume * volume)       OVER w AS v_sq,
         AVG(range_pct)             OVER w AS r_mean,
         AVG(range_pct * range_pct) OVER w AS r_sq
  FROM (
    SELECT symbol, open_time, volume,
           (high_price - low_price) / low_price * 100 AS range_pct
    FROM out_hive
  ) m
  WINDOW w AS (PARTITION BY symbol ORDER BY open_time ROWS BETWEEN 60 PRECEDING AND 1 PRECEDING)
) s
WHERE history = 60;

SELECT symbol, k,
       COUNT(*) AS minutes_tested,
       SUM(IF(volume_z > k, 1, 0)) AS volume_spikes,
       SUM(IF(price_z > k, 1, 0)) AS price_spikes,
       SUM(IF(volume_z > k OR price_z > k, 1, 0)) AS either
FROM zscores
LATERAL VIEW EXPLODE(ARRAY(2, 3, 4, 5)) t AS k
GROUP BY symbol, k
ORDER BY symbol, k;
