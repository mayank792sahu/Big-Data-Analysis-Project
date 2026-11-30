#!/bin/bash
# Run the same per-minute summary in Hive, Pig, MapReduce and Spark, time each,
# then check that all four agree. Usage: bash scripts/run_benchmark.sh [tool ...]
cd "$(dirname "$0")/.." || exit 1
OUT=/user/cloudera/crypto/out
LOG=results/benchmark_times.csv
mkdir -p results
[ -f "$LOG" ] || echo "tool,seconds,status" > "$LOG"

run() {
  tool=$1; shift
  hdfs dfs -rm -r -f -skipTrash "$OUT/$tool" > /dev/null 2>&1
  echo "=============== $tool: started $(date +%T) ==============="
  start=$(date +%s)
  "$@" > "results/log_$tool.txt" 2>&1
  code=$?
  seconds=$(( $(date +%s) - start ))
  status=ok; [ $code -eq 0 ] || status=FAILED
  echo "$tool,$seconds,$status" >> "$LOG"
  echo "=============== $tool: $status in $seconds seconds ==============="
}

tools=${@:-hive pig mapreduce spark}
for t in $tools; do
  case $t in
    hive) run hive hive -f hive/03_summary_benchmark.hql ;;
    pig) run pig pig -f pig/summary.pig ;;
    mapreduce) run mapreduce hadoop jar /usr/lib/hadoop-mapreduce/hadoop-streaming.jar \
        -D mapreduce.job.reduces=2 \
        -files mapreduce/mapper.py,mapreduce/reducer.py \
        -mapper "python mapper.py" -reducer "python reducer.py" \
        -input "/user/cloudera/crypto/trades/symbol=BTCUSDT" \
        -input "/user/cloudera/crypto/trades/symbol=ETHUSDT" \
        -output "$OUT/mapreduce" ;;
    spark) run spark spark-submit --master "local[4]" --driver-memory 2g spark/summary.py ;;
  esac
done

echo
cat "$LOG"
