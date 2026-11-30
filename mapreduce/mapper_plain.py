#!/usr/bin/env python
"""Mapper without in-mapper combining: emits one record for every trade."""
import os
import re
import sys

path = os.environ.get("mapreduce_map_input_file") or os.environ.get("map_input_file", "")
symbol = re.search(r"([A-Z]+USDT)", path).group(1)

for line in sys.stdin:
    f = line.split(",")
    open_time = int(f[4]) // 60000000 * 60000000
    sys.stdout.write("%s,%d\t%s,%s,%s,1\n" % (symbol, open_time, f[1], f[1], f[2]))
