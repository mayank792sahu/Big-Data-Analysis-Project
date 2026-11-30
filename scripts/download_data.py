"""Download one week of Binance spot trades and 1-minute klines, verifying checksums."""
import hashlib
import os
import ssl
import urllib.request
import zipfile

BASE = "https://data.binance.vision/data/spot/daily"
SYMBOLS = ["BTCUSDT", "ETHUSDT"]
DATES = ["2026-11-%02d" % d for d in range(16, 23)]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "raw")


# Python 3.13 rejects some antivirus/network CA certificates on a strict format rule.
# Relax only that rule; certificate chain and hostname are still verified.
CONTEXT = ssl.create_default_context()
CONTEXT.verify_flags &= ~getattr(ssl, "VERIFY_X509_STRICT", 0)


def fetch(url):
    with urllib.request.urlopen(url, timeout=120, context=CONTEXT) as response:
        return response.read()


def download(url, folder):
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, url.rsplit("/", 1)[1])
    expected = fetch(url + ".CHECKSUM").decode().split()[0]
    if os.path.exists(path):
        with open(path, "rb") as f:
            if hashlib.sha256(f.read()).hexdigest() == expected:
                return path
    data = fetch(url)
    if hashlib.sha256(data).hexdigest() != expected:
        raise ValueError("Checksum mismatch: " + url)
    with open(path, "wb") as f:
        f.write(data)
    return path


def count_rows(path):
    with zipfile.ZipFile(path) as z:
        name = z.namelist()[0]
        with z.open(name) as f:
            first = f.readline().decode().strip()
            rows = 1 + sum(1 for _ in f)
        return rows, z.getinfo(name).file_size, first


for kind in ["trades", "klines"]:
    total_rows = total_bytes = 0
    for symbol in SYMBOLS:
        for date in DATES:
            if kind == "trades":
                url = "%s/trades/%s/%s-trades-%s.zip" % (BASE, symbol, symbol, date)
            else:
                url = "%s/klines/%s/1m/%s-1m-%s.zip" % (BASE, symbol, symbol, date)
            path = download(url, os.path.join(ROOT, kind))
            rows, size, first = count_rows(path)
            total_rows += rows
            total_bytes += size
            print("%-34s %10d rows  checksum OK" % (os.path.basename(path), rows))
            if symbol == SYMBOLS[0] and date == DATES[0]:
                print("  first line:", first)
    print("TOTAL %s: %d rows, %.1f MB uncompressed\n" % (kind, total_rows, total_bytes / 1048576))
