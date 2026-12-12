"""Measure inference latency and clone freshness alongside independent SQL observer counters."""
import argparse
import json
import math
import os
import statistics
import time
from urllib.parse import urlsplit

import requests
import sql_tls


def observer(prefix):
    return sql_tls.connect(server=os.environ[prefix + "_SQL_DNS"], port=int(os.environ.get(prefix + "_SQL_PORT", "1433")),
                         database=os.environ[prefix + "_DB"], user=os.environ[prefix + "_OBSERVER"],
                         password=os.environ[prefix + "_OBSERVER_PASSWORD"], cafile=os.environ[prefix + "_CA"],
                         autocommit=True, login_timeout=8, timeout=10, appname="silk-load-observer")


def counters(connect):
    with connect() as cx, cx.cursor() as q:
        q.execute("""SELECT ISNULL(SUM(s.execution_count),0), ISNULL(SUM(s.total_logical_reads),0)
                     FROM sys.dm_exec_query_stats AS s CROSS APPLY sys.dm_exec_sql_text(s.sql_handle) AS t
                     WHERE t.text LIKE '%/*silk-' + 'clone-read*/%'
                     AND t.text NOT LIKE '%dm_exec_query_stats%'""")
        count, logical = q.fetchone()
        q.execute("""SELECT SUM(num_of_reads), SUM(num_of_bytes_read) FROM sys.dm_io_virtual_file_stats(DB_ID(), NULL)""")
        reads, read_bytes = q.fetchone()
        q.execute("SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')), DB_NAME(), sqlserver_start_time FROM sys.dm_os_sys_info")
        host, db, started = q.fetchone()
    return {"server": host, "db": db, "started": str(started), "scoringQueries": count, "scoringLogicalReads": logical,
            "databaseReads": reads, "databaseBytesRead": read_bytes}


def measure(url, sku, count, source, clone, receipt):
    if count < 2:
        raise ValueError("Use at least two scoring calls.")
    first = [counters(c) for c in (source, clone)]
    for row, host, database in zip(first, ["sourceSqlServer", "cloneSqlServer"], ["sourceDb", "cloneDb"]):
        if row["server"].casefold() != receipt[host].casefold() or row["db"] != receipt[database]:
            raise ValueError("Observer is connected to the wrong SQL instance or database.")
    times, ages, results = [], [], []
    for _ in range(count):
        started = time.perf_counter()
        response = requests.post(url, json={"sku": sku}, timeout=15, allow_redirects=False)
        response.raise_for_status()
        proof = response.json()
        if proof["snapshotId"] != receipt["snapshotId"] or proof["sku"] != sku:
            raise ValueError("Scoring response reports another snapshot or SKU.")
        times.append(1000 * (time.perf_counter() - started))
        ages.append(proof["cloneAgeSeconds"])
        results.append(proof["watermark"])
    second = [counters(c) for c in (source, clone)]
    deltas = []
    for before, after in zip(first, second):
        if any(before[k] != after[k] for k in ("server", "db", "started")):
            raise ValueError("Observer changed server, database or SQL restart epoch.")
        delta = {k: after[k] - before[k] for k in ("scoringQueries", "scoringLogicalReads", "databaseReads", "databaseBytesRead")}
        if min(delta.values()) < 0:
            raise ValueError("Counter reset; repeat the observation.")
        deltas.append(delta)
    if deltas[0]["scoringQueries"] or deltas[1]["scoringQueries"] < count:
        raise ValueError("Scoring reads leaked to source or are missing from the clone.")
    return {"requests": count, "latencyMs": {"median": round(statistics.median(times), 2),
            "p95": round(sorted(times)[math.ceil(.95 * count) - 1], 2)}, "maxCloneAgeSeconds": max(ages),
            "watermarks": sorted(set(results)), "source": deltas[0], "clone": deltas[1]}


if __name__ == "__main__":
    from pathlib import Path
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("endpoint")
    parser.add_argument("receipt", type=Path)
    parser.add_argument("--sku", default="A100")
    parser.add_argument("--requests", type=int, default=20)
    opts = parser.parse_args()
    parsed = urlsplit(opts.endpoint)
    if parsed.scheme != "https" and parsed.hostname not in ("localhost", "127.0.0.1"):
        parser.error("Use TLS or a loopback tunnel to the internal service.")
    receipt = json.loads(opts.receipt.read_text(encoding="utf-8-sig"))
    print(json.dumps(measure(opts.endpoint, opts.sku, opts.requests, lambda: observer("SOURCE"), lambda: observer("CLONE"), receipt), indent=2))
