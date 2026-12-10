"""Measure a fixed product lookup on loopback with one and two service slots."""

import argparse
import json
import math
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from http.client import HTTPConnection, HTTPException
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import BoundedSemaphore, Thread
from time import perf_counter, sleep
from uuid import uuid4


PROFILE_FILE = Path(__file__).resolve().parents[2] / "terraform" / "capacity-profile.json"
PROFILE = json.loads(PROFILE_FILE.read_text(encoding="utf-8"))
ROUTE = "/products/tea"
PRODUCT = {"sku": "tea", "unit_price_cents": 450}


class ProductHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != ROUTE:
            self.send_error(404)
            return
        with self.server.slots:
            sleep(PROFILE["service_time_ms"] / 1000)
            body = json.dumps(PRODUCT).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    def log_message(self, *args):
        pass


def run_client(port):
    observations = []
    for _ in range(PROFILE["requests_per_client"]):
        started = perf_counter()
        connection = HTTPConnection("127.0.0.1", port, timeout=2)
        try:
            connection.request("GET", ROUTE)
            response = connection.getresponse()
            ok = response.status == 200 and json.loads(response.read()) == PRODUCT
        except (OSError, HTTPException, ValueError):
            ok = False
        finally:
            connection.close()
        observations.append((ok, (perf_counter() - started) * 1000))
    return observations


def summarize(slots, observations, elapsed_s):
    successful = sum(ok for ok, _ in observations)
    attempts = len(observations)
    durations = sorted(latency for _, latency in observations)
    p95_ms = durations[math.ceil(attempts * 0.95) - 1]
    goodput = successful / elapsed_s
    available = successful / attempts
    ceiling = min(slots, PROFILE["clients"]) * 1000 / PROFILE["service_time_ms"]
    checks = {
        "goodput": goodput >= PROFILE["target_goodput_rps"],
        "latency": p95_ms <= PROFILE["target_p95_ms"],
        "availability": available >= PROFILE["target_availability"],
    }
    return {
        "slots": slots,
        "attempts": attempts,
        "successful": successful,
        "elapsed_seconds": elapsed_s,
        "p95_ms": p95_ms,
        "availability": available,
        "goodput_rps": goodput,
        "modeled_ceiling_rps": ceiling,
        "measured_fraction_of_ceiling": goodput / ceiling,
        "slo_checks": checks,
        "meets_all_slos": all(checks.values()),
    }


def run_trial(slots):
    with ThreadingHTTPServer(("127.0.0.1", 0), ProductHandler) as server:
        server.slots = BoundedSemaphore(slots)
        serving = Thread(target=server.serve_forever, kwargs={"poll_interval": 0.05})
        serving.start()
        try:
            with ThreadPoolExecutor(max_workers=PROFILE["clients"]) as pool:
                started = perf_counter()
                batches = [pool.submit(run_client, server.server_port) for _ in range(PROFILE["clients"])]
                observations = [sample for batch in batches for sample in batch.result()]
                elapsed = perf_counter() - started
        finally:
            server.shutdown()
            serving.join()
    return summarize(slots, observations, elapsed)


def run():
    return {
        "run_id": str(uuid4()),
        "started_utc": datetime.now(timezone.utc).isoformat(),
        "profile": PROFILE,
        "trials": [run_trial(slots) for slots in (1, 2)],
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, help="Write the JSON report to a new file")
    args = parser.parse_args()
    report = json.dumps(run(), indent=2)
    if args.output:
        with args.output.open("x", encoding="utf-8") as destination:
            print(report, file=destination)
    else:
        print(report)
