-- Per-minute summary in Pig. The symbol is not in the files, so each folder is loaded separately.
btc = LOAD '/user/cloudera/crypto/trades/symbol=BTCUSDT' USING PigStorage(',')
      AS (trade_id:long, price:double, qty:double, quote_qty:double, trade_time:long);
eth = LOAD '/user/cloudera/crypto/trades/symbol=ETHUSDT' USING PigStorage(',')
      AS (trade_id:long, price:double, qty:double, quote_qty:double, trade_time:long);

btc2 = FOREACH btc GENERATE 'BTCUSDT' AS symbol, (trade_time / 60000000L) * 60000000L AS open_time, price, qty;
eth2 = FOREACH eth GENERATE 'ETHUSDT' AS symbol, (trade_time / 60000000L) * 60000000L AS open_time, price, qty;
trades = UNION btc2, eth2;

grouped = GROUP trades BY (symbol, open_time) PARALLEL 2;
summary = FOREACH grouped GENERATE
              FLATTEN(group) AS (symbol, open_time),
              MAX(trades.price) AS high_price,
              MIN(trades.price) AS low_price,
              SUM(trades.qty) AS volume,
              COUNT(trades) AS trade_count;

STORE summary INTO '/user/cloudera/crypto/out/pig' USING PigStorage(',');
