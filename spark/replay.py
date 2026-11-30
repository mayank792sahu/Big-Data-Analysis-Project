#!/usr/bin/env python
"""Replay stored trades over a local socket, as if they were arriving live.

Usage: python replay.py [speed] [hours]   (default 60x speed, 2 hours of data)
Window: 2026-11-20 from 12:00 UTC. Line format: symbol,trade_time,price,qty
"""
import calendar
import heapq
import os
import socket
import subprocess
import sys
import time

DAY = "2026-11-20"
START_HOUR = 12
PORT = 9999

speed = float(sys.argv[1]) if len(sys.argv) > 1 else 60.0
hours = float(sys.argv[2]) if len(sys.argv) > 2 else 2.0
folder = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "raw", "trades")
start = (calendar.timegm(time.strptime(DAY, "%Y-%m-%d")) + START_HOUR * 3600) * 1000000
end = start + int(hours * 3600 * 1000000)


def trades(symbol):
    path = os.path.join(folder, "%s-trades-%s.zip" % (symbol, DAY))
    unzip = subprocess.Popen(["unzip", "-p", path], stdout=subprocess.PIPE)
    for line in iter(unzip.stdout.readline, b""):
        f = line.decode("ascii").split(",")
        t = int(f[4])
        if t >= end:
            break
        if t >= start:
            yield (t, symbol, f[1], f[2])
    unzip.kill()


server = socket.socket()
server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
server.bind(("127.0.0.1", PORT))
server.listen(1)
sys.stdout.write("Waiting for Spark on port %d ...\n" % PORT)
sys.stdout.flush()
conn = server.accept()[0]
sys.stdout.write("Connected. Replaying %.1f hours at %.0fx speed.\n" % (hours, speed))
sys.stdout.flush()

clock = None
second = None
sent = 0
buf = []
for t, symbol, price, qty in heapq.merge(trades("BTCUSDT"), trades("ETHUSDT")):
    s = t // 1000000
    if s != second:
        if buf:
            conn.sendall("".join(buf).encode("ascii"))
            buf = []
        second = s
        if clock is None:
            clock = (time.time(), s)
        wait = clock[0] + (s - clock[1]) / speed - time.time()
        if wait > 0:
            time.sleep(wait)
    buf.append("%s,%d,%s,%s\n" % (symbol, t, price, qty))
    sent += 1

buf.append("END\n")
conn.sendall("".join(buf).encode("ascii"))
sys.stdout.write("Sent %d trades in %.1f seconds.\n" % (sent, time.time() - clock[0]))
sys.stdout.flush()
time.sleep(30)
conn.close()
