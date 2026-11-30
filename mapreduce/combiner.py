#!/usr/bin/env python
"""Combiner: merges values of the same key on the map side. Keeps the key<TAB>value format."""
import sys


def emit(key, row):
    if key is not None:
        sys.stdout.write("%s\t%r,%r,%r,%d\n" % (key, row[0], row[1], row[2], row[3]))


current, total = None, None
for line in sys.stdin:
    key, value = line.rstrip("\n").split("\t")
    high, low, volume, count = value.split(",")
    high, low, volume, count = float(high), float(low), float(volume), int(count)
    if key != current:
        emit(current, total)
        current, total = key, [high, low, volume, count]
    else:
        total[0] = max(total[0], high)
        total[1] = min(total[1], low)
        total[2] += volume
        total[3] += count
emit(current, total)
