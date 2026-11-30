"""Per-minute summary with Spark RDDs (Spark 1.6, Python 2.6)."""
from pyspark import SparkContext

BASE = "/user/cloudera/crypto"


def parser(symbol):
    def parse(line):
        f = line.split(",")
        price = float(f[1])
        open_time = int(f[4]) // 60000000 * 60000000
        return ((symbol, open_time), (price, price, float(f[2]), 1))
    return parse


def merge(a, b):
    return (max(a[0], b[0]), min(a[1], b[1]), a[2] + b[2], a[3] + b[3])


sc = SparkContext(appName="crypto-minute-summary")
parts = [sc.textFile("%s/trades/symbol=%s" % (BASE, s)).map(parser(s))
         for s in ("BTCUSDT", "ETHUSDT")]
(sc.union(parts)
   .reduceByKey(merge, 2)
   .map(lambda kv: "%s,%d,%r,%r,%r,%d" % (kv[0] + kv[1]))
   .saveAsTextFile(BASE + "/out/spark"))
sc.stop()
