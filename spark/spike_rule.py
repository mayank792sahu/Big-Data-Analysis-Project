"""Minute state and spike rule used by the streaming job (same rule as hive/05_spikes.hql)."""
import math
import time

WINDOW = 60


def merge(a, b):
    return (max(a[0], b[0]), min(a[1], b[1]), a[2] + b[2], a[3] + b[3])


def limit(values):
    n = float(len(values))
    mean = sum(values) / n
    variance = sum([v * v for v in values]) / n - mean * mean
    return mean + 3 * math.sqrt(max(variance, 0.0))


class Detector(object):
    def __init__(self):
        self.open = {}      # (symbol, minute) -> (high, low, volume, count)
        self.history = {}   # symbol -> list of (volume, range_pct)
        self.alerts = []    # (symbol, minute, volume_spike, price_spike)
        self.tested = 0

    def add(self, key, value):
        if key in self.open:
            self.open[key] = merge(self.open[key], value)
        else:
            self.open[key] = value

    def close_finished(self, everything=False):
        """A minute is finished once a later minute of the same coin has arrived."""
        latest = {}
        for symbol, minute in self.open:
            latest[symbol] = max(minute, latest.get(symbol, 0))
        for key in sorted(self.open):
            symbol, minute = key
            if everything or minute < latest[symbol]:
                self.evaluate(symbol, minute, self.open.pop(key))

    def evaluate(self, symbol, minute, row):
        high, low, volume, count = row
        range_pct = (high - low) / low * 100
        past = self.history.setdefault(symbol, [])
        label = "%s %s trades=%-6d volume=%-10.2f range=%.3f%%" % (
            symbol, time.strftime("%H:%M", time.gmtime(minute // 1000000)), count, volume, range_pct)
        if len(past) == WINDOW:
            self.tested += 1
            v = int(volume > limit([p[0] for p in past]))
            p = int(range_pct > limit([q[1] for q in past]))
            if v or p:
                self.alerts.append((symbol, minute, v, p))
                kinds = " + ".join([name for name, hit in (("VOLUME", v), ("PRICE", p)) if hit])
                print("*** ALERT %s  [%s spike]" % (label, kinds))
            else:
                print("          %s" % label)
        else:
            print("  warm-up %s" % label)
        past.append((volume, range_pct))
        del past[:-WINDOW]
