"""Chart of one week of prices with spike minutes marked (runs on Windows, uses the klines).

Same rule as hive/05_spikes.hql. Klines equal our own summaries (see validation).
"""
import datetime
import io
import os
import sys
import zipfile

import matplotlib
matplotlib.use("Agg")
import matplotlib.dates as mdates
import matplotlib.pyplot as plt

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(root, "spark"))
from spike_rule import WINDOW, limit

fig, axes = plt.subplots(2, 1, figsize=(10, 6.5), dpi=200, sharex=True)
for ax, symbol in zip(axes, ["BTCUSDT", "ETHUSDT"]):
    times, close, volume, ranges = [], [], [], []
    for day in range(16, 23):
        z = zipfile.ZipFile(os.path.join(root, "data", "raw", "klines", "%s-1m-2026-11-%d.zip" % (symbol, day)))
        for line in io.TextIOWrapper(z.open(z.namelist()[0])):
            f = line.split(",")
            times.append(datetime.datetime.fromtimestamp(int(f[0]) / 1e6, datetime.timezone.utc))
            high, low = float(f[2]), float(f[3])
            close.append(float(f[4]))
            volume.append(float(f[5]))
            ranges.append((high - low) / low * 100)
    v = [i for i in range(WINDOW, len(times)) if volume[i] > limit(volume[i - WINDOW:i])]
    p = [i for i in range(WINDOW, len(times)) if ranges[i] > limit(ranges[i - WINDOW:i])]
    print(symbol, "volume spikes", len(v), "price spikes", len(p))
    ax.plot(times, close, color="#555555", lw=0.6, label="Price")
    ax.scatter([times[i] for i in p], [close[i] for i in p], s=11, color="#d55e00", label="Price spike", zorder=3)
    ax.set_title(symbol, fontsize=10, loc="left")
    ax.set_ylabel("USDT")
    ax.spines[["top", "right"]].set_visible(False)
    ax.legend(fontsize=8, frameon=False)
axes[-1].xaxis.set_major_formatter(mdates.DateFormatter("%d Nov"))
axes[-1].set_xlabel("2026 (UTC)")
fig.tight_layout()
os.makedirs(os.path.join(root, "report"), exist_ok=True)
fig.savefig(os.path.join(root, "report", "price_spikes.png"))
