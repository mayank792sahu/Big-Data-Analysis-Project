#!/usr/bin/env python
"""Mapper: aggregate trades per (symbol, minute) in memory, then emit (in-mapper combining)."""
import os
import re
import sys

path = os.environ.get("mapreduce_map_input_file") or os.environ.get("map_input_file", "")
symbol = re.search(r"([A-Z]+USDT)", path).group(1)

minutes = {}
for line in sys.stdin:
    fields = line.split(",")
    price = float(fields[1])
    qty = float(fields[2])
    open_time = int(fields[4]) // 60000000 * 60000000
    row = minutes.get(open_time)
    if row is None:
        minutes[open_time] = [price, price, qty, 1]
    else:
        if price > row[0]:
            row[0] = price
        if price < row[1]:
            row[1] = price
        row[2] += qty
        row[3] += 1

for open_time, row in minutes.items():
    sys.stdout.write("%s,%d\t%r,%r,%r,%d\n" % (symbol, open_time, row[0], row[1], row[2], row[3]))
