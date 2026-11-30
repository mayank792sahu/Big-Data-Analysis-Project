-- External tables over the raw CSV files already in HDFS (no data is copied).
CREATE DATABASE IF NOT EXISTS crypto;
USE crypto;

CREATE EXTERNAL TABLE IF NOT EXISTS trades (
  trade_id       BIGINT,
  price          DOUBLE,
  qty            DOUBLE,
  quote_qty      DOUBLE,
  trade_time     BIGINT,   -- microseconds since 1970-01-01 UTC
  is_buyer_maker BOOLEAN,
  is_best_match  BOOLEAN
)
PARTITIONED BY (symbol STRING)
ROW FORMAT DELIMITED FIELDS TERMINATED BY ','
STORED AS TEXTFILE
LOCATION '/user/cloudera/crypto/trades';

CREATE EXTERNAL TABLE IF NOT EXISTS klines (
  open_time       BIGINT,  -- microseconds, start of the minute
  open_price      DOUBLE,
  high_price      DOUBLE,
  low_price       DOUBLE,
  close_price     DOUBLE,
  volume          DOUBLE,
  close_time      BIGINT,
  quote_volume    DOUBLE,
  trade_count     BIGINT,
  taker_buy_base  DOUBLE,
  taker_buy_quote DOUBLE,
  unused          STRING
)
PARTITIONED BY (symbol STRING)
ROW FORMAT DELIMITED FIELDS TERMINATED BY ','
STORED AS TEXTFILE
LOCATION '/user/cloudera/crypto/klines';

-- Register the symbol=... folders as partitions.
MSCK REPAIR TABLE trades;
MSCK REPAIR TABLE klines;

SHOW PARTITIONS trades;
SHOW PARTITIONS klines;
SELECT * FROM trades WHERE symbol = 'BTCUSDT' LIMIT 3;
