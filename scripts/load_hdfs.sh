#!/bin/bash
# Run inside the Cloudera VM: unzips each file directly into HDFS (no local copy).
# Layout: <base>/trades/symbol=BTCUSDT/BTCUSDT-trades-2026-11-16.csv
set -e -o pipefail

SRC="$(cd "$(dirname "$0")/../data/raw" && pwd)"
DEST=/user/cloudera/crypto

for kind in trades klines; do
  for zip in "$SRC/$kind"/*.zip; do
    name=$(basename "$zip" .zip)
    symbol=${name%%-*}
    dir="$DEST/$kind/symbol=$symbol"
    hdfs dfs -mkdir -p "$dir"
    if hdfs dfs -test -e "$dir/$name.csv"; then
      echo "skip  $name"
      continue
    fi
    echo "load  $name"
    unzip -p "$zip" | hdfs dfs -D dfs.replication=1 -put - "$dir/$name.csv"
  done
done

echo
hdfs dfs -du -h "$DEST"
echo "Trade rows (expected 52025719):"
hdfs dfs -cat "$DEST/trades/*/*.csv" | wc -l
echo "Kline rows (expected 20160):"
hdfs dfs -cat "$DEST/klines/*/*.csv" | wc -l
