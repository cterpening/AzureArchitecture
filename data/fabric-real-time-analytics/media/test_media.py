"""Run with unittest. Set MEDIA_KUSTO_PORT to include the local Kusto engine test."""
import base64
import json
import os
from pathlib import Path
import subprocess
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import UUID, uuid4

from azure.eventhub import EventData, EventDataBatch
import fabric_items
from send import send

HERE = Path(__file__).resolve().parent


def trace():
    return [json.loads(line) for line in subprocess.check_output(
        ["node", str(HERE / "trace.mjs")], text=True).splitlines()]


def definition(item):
    part = item["definition"]["parts"][0]
    return json.loads(base64.b64decode(part["payload"]))


def items():
    return fabric_items.render(*(str(UUID(int=i)) for i in range(1, 5)), "MediaDB",
                               "https://demo.z1.kusto.fabric.microsoft.com")


class Producer:
    def __init__(self):
        self.sent = []

    def create_batch(self):
        return EventDataBatch(max_size_in_bytes=550)

    def send_batch(self, batch):
        self.sent.append(len(batch))


class MediaTests(unittest.TestCase):
    def test_playing_waiting_pause_failure_and_recovery(self):
        rows = [x["Envelope"] for x in trace()]
        self.assertEqual(len({x["sessionId"] for x in rows}), 7)
        self.assertEqual([(x["startupMs"], x["playedMs"], x["stalledMs"]) for x in rows[:3]],
                         [(1000, 6000, 4000), (1000, 6000, 4000), (500, 6000, 0)])
        self.assertEqual((rows[4]["outcome"], rows[4]["startupMs"], rows[4]["playedMs"]), ("error", None, 0))
        self.assertEqual(rows, [x["Envelope"] for x in trace()])

    def test_eventhub_batches_and_invalid_record(self):
        producer = Producer()
        send(map(json.dumps, trace()), producer, EventData)
        self.assertEqual(sum(producer.sent), 7)
        self.assertGreater(len(producer.sent), 1)
        with self.assertRaises(ValueError):
            send(['{"Envelope":{}}'], producer, EventData)
        row = trace()[0]
        row["Envelope"]["contentId"] = "X" * 1000
        with self.assertRaises(ValueError):
            send([json.dumps(row)], producer, EventData)

    def test_fabric_item_connections(self):
        result = items()
        graph = definition(result["eventstream"])
        source, = graph["sources"]
        stream, = graph["streams"]
        target, = graph["destinations"]
        self.assertEqual(source["properties"]["consumerGroupName"], "media-qoe")
        self.assertEqual(stream["inputNodes"], [{"name": source["name"]}])
        self.assertEqual(target["inputNodes"], [{"name": stream["name"]}])
        self.assertEqual(target["properties"]["itemId"], str(UUID(int=2)))
        self.assertEqual(target["properties"]["dataIngestionMode"], "ProcessedIngestion")
        self.assertEqual(target["properties"]["tableName"], "MediaRaw")
        dash = definition(result["dashboard"])
        queries = {q["id"]: q for q in dash["queries"]}
        self.assertEqual(len(queries), 2)
        self.assertEqual(dash["dataSources"][0]["databaseArtifactId"], str(UUID(int=3)))
        for tile in dash["tiles"]:
            q = queries[tile["queryRef"]["queryId"]]
            self.assertEqual(q["dataSource"]["dataSourceId"], dash["dataSources"][0]["id"])

    @unittest.skipUnless(os.environ.get("MEDIA_KUSTO_PORT"), "set MEDIA_KUSTO_PORT for the engine test")
    def test_kusto_policy_dashboard_alert_and_replay(self):
        db = "QoE" + uuid4().hex
        port = int(os.environ["MEDIA_KUSTO_PORT"])
        def run(csl, management=False, database=db):
            route = "mgmt" if management else "query"
            req = Request(f"http://127.0.0.1:{port}/v1/rest/{route}",
                          data=json.dumps({"db": database, "csl": csl}).encode(),
                          headers={"Content-Type": "application/json"})
            try:
                with urlopen(req, timeout=90) as response:
                    result = json.load(response)
            except HTTPError as exc:
                raise AssertionError(csl.splitlines()[0] + "\n" + exc.read().decode()) from exc
            self.assertNotIn("error", result, result)
            table = result["Tables"][0]
            return [dict(zip([c["ColumnName"] for c in table["Columns"]], row)) for row in table["Rows"]]

        run(f'.create database {db} persist (@"/kustodata/dbs/{db}/md", @"/kustodata/dbs/{db}/data")',
            management=True, database="")
        for cmd in (HERE / "schema.kql").read_text().split("\n\n"):
            run(cmd, management=True)
        rows = trace()
        invalid = dict(rows[0]["Envelope"], schema=99, sessionId="bad-version")
        raw = [x["Envelope"] for x in rows] + [rows[0]["Envelope"], invalid]
        data = ", ".join("dynamic(" + json.dumps(x) + ")" for x in raw)
        run(".set-or-append MediaRaw <| datatable(Envelope:dynamic)[" + data + "]", management=True)
        self.assertEqual(run("MediaRaw | count")[0]["Count"], 9)
        self.assertEqual(run("MediaSessions | count")[0]["Count"], 8)
        dashboard = definition(items()["dashboard"])
        def query_at(time, index):
            return run("set query_now = datetime(2026-01-15T" + time + "Z);\n" + dashboard["queries"][index]["text"])
        snapshots = query_at("12:10:30", 0)
        self.assertEqual(len(snapshots), 4)
        first = next(r for r in snapshots if r["Cdn"] == "cdn-a" and r["Breached"])
        self.assertEqual((first["Sessions"], first["RebufferPct"], first["MeanStartupMs"]), (2, 40, 1000))
        early = {r["Cohort"]: r for r in query_at("12:05:30", 1)}
        self.assertEqual(early["east/cdn-a"]["AlertValue"], 1)
        self.assertTrue(early["east/cdn-a"]["Breached"])
        self.assertFalse(early["east/cdn-b"]["Breached"])
        self.assertEqual(early["east/cdn-c"]["Failures"], 1)
        self.assertFalse(early["east/cdn-c"]["Breached"])
        recovered = {r["Cohort"]: r for r in query_at("12:10:30", 1)}
        self.assertFalse(recovered["east/cdn-a"]["Breached"])
        self.assertEqual(recovered["east/cdn-a"]["RebufferPct"], 0)
        self.assertEqual(recovered["east/cdn-a"]["AlertValue"], 0)
        failed = dict(rows[4]["Envelope"], sessionId="another-failed-start")
        run(".set-or-append MediaRaw <| print Envelope=dynamic(" + json.dumps(failed) + ")", management=True)
        after = {r["Cohort"]: r for r in query_at("12:05:30", 1)}
        self.assertEqual((after["east/cdn-c"]["Failures"], after["east/cdn-c"]["AlertValue"]), (2, 1))


if __name__ == "__main__":
    unittest.main()
