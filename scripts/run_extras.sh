#!/bin/bash
# Extra experiments. Usage: bash scripts/run_extras.sh [hdfs combiner orc threshold]
cd "$(dirname "$0")/.." || exit 1
BASE=/user/cloudera/crypto
TIMES=results/extra_times.csv
[ -f "$TIMES" ] || echo "experiment,seconds,status" > "$TIMES"

timed() {
  name=$1; shift
  echo "--- $name: started $(date +%T)"
  start=$(date +%s)
  "$@" > "results/log_$name.txt" 2>&1
  code=$?
  seconds=$(( $(date +%s) - start ))
  status=ok; [ $code -eq 0 ] || status=FAILED
  echo "$name,$seconds,$status" >> "$TIMES"
  echo "--- $name: $status in $seconds seconds"
}

# One day (20 November) of both coins.
mr() {
  name=$1; shift
  hdfs dfs -rm -r -f -skipTrash "$BASE/out/$name" > /dev/null 2>&1
  timed "$name" hadoop jar /usr/lib/hadoop-mapreduce/hadoop-streaming.jar \
    -D mapreduce.job.reduces=2 \
    -files mapreduce/mapper.py,mapreduce/mapper_plain.py,mapreduce/combiner.py,mapreduce/reducer.py \
    "$@" -reducer "python reducer.py" \
    -input "$BASE/trades/symbol=BTCUSDT/*2026-11-20.csv" \
    -input "$BASE/trades/symbol=ETHUSDT/*2026-11-20.csv" \
    -output "$BASE/out/$name"
  grep -E "Map input records|Map output records|Combine output records|Reduce shuffle bytes|Reduce output records" "results/log_$name.txt"
}

for step in ${@:-hdfs combiner orc threshold}; do
  echo; echo "=============== $step ==============="
  case $step in
    hdfs)
      hdfs fsck $BASE/trades -files -blocks 2>&1 | tee results/hdfs_fsck.txt \
        | grep -E "Total size|Total files|Total blocks|Default replication|Average block replication|Corrupt blocks|is HEALTHY"
      ;;
    combiner)
      mr mr_no_combiner -mapper "python mapper_plain.py"
      mr mr_combiner -mapper "python mapper_plain.py" -combiner "python combiner.py"
      mr mr_in_mapper -mapper "python mapper.py"
      echo "Output rows of each version (expected 2880):"
      for n in mr_no_combiner mr_combiner mr_in_mapper; do
        echo "$n $(hdfs dfs -cat "$BASE/out/$n/part-*" | wc -l)"
      done
      ;;
    orc)
      timed orc_convert hive -f hive/06_make_orc.hql
      timed query_text hive --hivevar source=trades -f hive/07_format_query.hql
      grep -A1 "^minutes" results/log_query_text.txt
      timed query_orc hive --hivevar source=trades_orc -f hive/07_format_query.hql
      grep -A1 "^minutes" results/log_query_orc.txt
      echo "Storage used (text, then ORC):"
      hdfs dfs -du -s -h $BASE/trades /user/hive/warehouse/crypto.db/trades_orc | tee results/format_sizes.txt
      ;;
    threshold)
      hive -f hive/08_threshold.hql 2>&1 | tee results/08_threshold.txt | grep -E "^(symbol|BTCUSDT|ETHUSDT)|FAILED"
      ;;
  esac
done

echo; cat "$TIMES"
