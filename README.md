# Real-Time Detection of Price and Volume Spikes in Cryptocurrency Trades

Big Data analysis of **52 million real Binance trades** (BTCUSDT and ETHUSDT, 16 to 22 November 2026) on a single-node Cloudera cluster, using HDFS, MapReduce, Pig, Hive, Spark and Spark Streaming.

## Problem

Find the minutes in which trading volume or price movement is unusually high compared with the recent past.

A minute is a **spike** when its volume, or its price range `(high - low) / low`, is more than 3 standard deviations above the mean of the previous 60 minutes for the same coin.

The real-time part is **simulated**: stored trades are replayed into Spark Streaming at 60 times their original speed.

## Architecture

```
Binance files -> HDFS -> MapReduce / Pig / Hive / Spark -> per-minute summaries -> batch spikes
                  |                                              |
                  |                                   validation against Binance klines
                  +-> replay script -> Spark Streaming -> live spike alerts
```

## Results

**Validation**

- Per-minute trade count, volume, high and low match Binance's published figures for all 20,160 minutes.
- Pig, MapReduce and Spark outputs match Hive on all 20,160 rows.
- Streaming alerts match batch alerts: 13 of 13 in the test hour.

**Benchmark: per-minute summary of all trades (one run each)**

| Tool | Time |
|---|---|
| MapReduce (in-mapper combining) | 115 s |
| Spark (`local[4]` mode) | 139 s |
| Pig | 213 s |
| Hive | 249 s |

These are single runs on one virtual machine, with different execution settings, so they are indicative only.

**MapReduce combining (one day, 10 million trades)**

| Version | Time | Shuffled data |
|---|---|---|
| No combiner | 485 s | 695 MB |
| Combiner | 39 s | 235 KB |
| In-mapper combining | 28 s | 234 KB |

**Storage format**

| Format | Size | Aggregation job |
|---|---|---|
| Text (CSV) | 3.7 GB | 109 s |
| ORC | 274 MB | 60 s |

**Streaming:** 918,514 trades in 2-second batches, median processing time 0.89 s per batch (maximum 1.48 s).

![Prices with spike minutes marked](report/price_spikes.png)

## Project structure

| Folder | Contents |
|---|---|
| `scripts/` | Data download, HDFS load, benchmark and comparison scripts, price chart |
| `hive/` | Tables, validation, summary, cross-check, spikes, ORC and threshold queries |
| `pig/` | Per-minute summary in Pig Latin |
| `mapreduce/` | Hadoop Streaming mappers, combiner and reducer |
| `spark/` | Batch summary, replay script, streaming job and spike rule |
| `results/` | Outputs from the runs reported above |

## Environment

Cloudera QuickStart VM (CDH 5.13.0) with Hadoop 2.6.0, Pig 0.12.0, Spark 1.6.0 and Python 2.6.6, about 8 GB RAM. The data download and chart run on the host with Python 3.

## How to run

### 1. Get the data (host machine)

```bash
python scripts/download_data.py
```

This downloads about 373 MB from [Binance public data](https://data.binance.vision) into `data/raw/` and verifies each file's SHA-256 checksum.

### 2. Prepare the VM

Share the project folder with the VM (this guide assumes `/media/sf_Project`), start ZooKeeper, HDFS, YARN and Hive, then:

```bash
cd /media/sf_Project
bash scripts/load_hdfs.sh
```

### 3. Batch analysis (in this order)

```bash
mkdir -p results
hive -f hive/01_create_tables.hql
hive -f hive/02_validate_minutes.hql     # check against Binance klines
bash scripts/run_benchmark.sh            # Hive, Pig, MapReduce, Spark
hive -f hive/04_cross_check.hql          # all tools agree
hive -f hive/05_spikes.hql               # batch spike detection
```

### 4. Simulated real-time stream (two terminals)

Terminal 1:

```bash
python spark/replay.py
```

Terminal 2, once terminal 1 shows "Waiting":

```bash
spark-submit --master "local[2]" --py-files spark/spike_rule.py spark/stream_spikes.py
```

Then compare with the batch results:

```bash
python scripts/compare_alerts.py
```

### 5. Additional experiments

```bash
bash scripts/run_extras.sh               # HDFS report, combiner, ORC, thresholds
```

The price chart is drawn on the host (needs `matplotlib`):

```bash
python scripts/price_chart.py
```

## Limitations

- Single-node cluster, so scaling across machines is not shown.
- One timing run per experiment.
- The stream is replayed historical data, not a live feed.
- Alerts have not been evaluated against labelled market events.

## Author

Mayank Sahu, MSc Data Science. Course project for Big Data Analysis (MDS 508-5).
