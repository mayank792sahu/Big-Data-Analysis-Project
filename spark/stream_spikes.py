"""Spark Streaming job: summarise replayed trades per minute and raise spike alerts."""
import os
import sys
import time

from pyspark import SparkContext
from pyspark.streaming import StreamingContext

from spike_rule import Detector, merge

BATCH_SECONDS = 2
RESULTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "results")

detector = Detector()
stats = []          # (trades in batch, processing seconds)
finished = []


def parse(line):
    if line == "END":
        return ("END", (0.0, 0.0, 0.0, 0))
    symbol, t, price, qty = line.split(",")
    price = float(price)
    return ((symbol, int(t) // 60000000 * 60000000), (price, price, float(qty), 1))


def handle(rdd):
    began = time.time()
    rows = rdd.map(parse).reduceByKey(merge).collect()
    if not rows:
        return
    trades = 0
    end = False
    for key, value in rows:
        if key == "END":
            end = True
        else:
            trades += value[3]
            detector.add(key, value)
    detector.close_finished(everything=end)
    stats.append((trades, time.time() - began))
    sys.stdout.flush()
    if end:
        finished.append(True)


sc = SparkContext(appName="crypto-stream-spikes")
sc.setLogLevel("ERROR")
ssc = StreamingContext(sc, BATCH_SECONDS)
ssc.socketTextStream("127.0.0.1", 9999).foreachRDD(handle)
ssc.start()
while not finished:
    ssc.awaitTerminationOrTimeout(2)
ssc.stop(True, False)

out = open(os.path.join(RESULTS, "stream_alerts.csv"), "w")
for alert in detector.alerts:
    out.write("%s,%d,%d,%d\n" % alert)
out.close()

times = sorted([s[1] for s in stats])
print("\n===== STREAMING SUMMARY =====")
print("Batches: %d (every %d s)" % (len(stats), BATCH_SECONDS))
print("Trades processed: %d" % sum([s[0] for s in stats]))
print("Processing time per batch: median %.2f s, max %.2f s" % (times[len(times) // 2], times[-1]))
print("Minutes tested: %d, alerts: %d" % (detector.tested, len(detector.alerts)))
