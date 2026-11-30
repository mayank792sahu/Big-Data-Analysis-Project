#!/usr/bin/env python
"""Compare streaming alerts with the batch (Hive) alerts for the same minutes."""
import calendar
import os
import subprocess
import sys
import time

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
# Replay starts 2026-11-20 12:00 UTC; the first hour is warm-up, the second is tested.
first = (calendar.timegm(time.strptime("2026-11-20 13", "%Y-%m-%d %H"))) * 1000000
last = first + 3600 * 1000000

stream = set()
for line in open(os.path.join(root, "results", "stream_alerts.csv")):
    s, t, v, p = line.strip().split(",")
    stream.add((s, int(t), int(v), int(p)))

query = ("SELECT symbol, open_time, volume_spike, price_spike FROM crypto.spikes "
         "WHERE open_time >= %d AND open_time < %d AND (volume_spike = 1 OR price_spike = 1)" % (first, last))
process = subprocess.Popen(["hive", "-S", "-e", query], stdout=subprocess.PIPE)
output = process.communicate()[0].decode("utf-8")
if process.returncode != 0:
    sys.exit("Hive query failed")
batch = set()
for line in output.splitlines():
    f = line.split("\t")
    if len(f) == 4:
        batch.add((f[0], int(f[1]), int(f[2]), int(f[3])))

sys.stdout.write("Batch alerts:     %d\n" % len(batch))
sys.stdout.write("Streaming alerts: %d\n" % len(stream))
sys.stdout.write("Matching:         %d\n" % len(batch & stream))
sys.stdout.write("Only in batch:    %d\n" % len(batch - stream))
sys.stdout.write("Only in stream:   %d\n" % len(stream - batch))
