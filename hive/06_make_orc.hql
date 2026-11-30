-- Copy the text trades into a columnar ORC table.
USE crypto;
DROP TABLE IF EXISTS trades_orc;
CREATE TABLE trades_orc STORED AS ORC AS
SELECT trade_id, price, qty, quote_qty, trade_time, is_buyer_maker, is_best_match, symbol
FROM trades;
