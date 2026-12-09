from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
import json
import os
from pathlib import Path
import sys
from threading import Event
import time
import unittest
from unittest.mock import Mock, patch
from uuid import uuid4

import azure.functions as func
from cryptography.hazmat.primitives.asymmetric import rsa
import jwt
import pytds
from redis import Redis
from redis.exceptions import ConnectionError as RedisUnavailable

APP = Path(__file__).resolve().parents[1] / "app"
sys.path.insert(0, str(APP))
from api import app
from access import caller, Denied
import function_app
from workflow import Catalog, Conflict, item_key, PUBLISH


def request(method, body, key):
    return func.HttpRequest(method, "https://example.invalid/api/items/one", body=json.dumps(body).encode(),
                            headers={"Authorization": "Bearer sample", "Idempotency-Key": key}, route_params={"item": "one"})


class Routes(unittest.TestCase):
    def test_signed_caller_is_scoped_to_tenant_audience_and_role(self):
        key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        tenant, oid = str(uuid4()), str(uuid4())
        claims = {"tid":tenant, "oid":oid, "aud":"test-api", "exp":int(time.time()) + 60,
                  "iss":"https://login.microsoftonline.com/" + tenant + "/v2.0", "roles":["Cache.Items.ReadWrite"]}
        with patch.dict(os.environ, TENANT_ID=tenant, API_AUDIENCE="test-api"), patch("access.keyset") as jwks:
            jwks.return_value.get_signing_key_from_jwt.return_value.key = key.public_key()
            self.assertEqual(caller("Bearer " + jwt.encode(claims, key, algorithm="RS256")), tenant + ":" + oid)
            for changed, status in [({"aud":"another"},401), ({"exp":1},401), ({"roles":[]},403), ({"tid":str(uuid4())},403)]:
                with self.assertRaises(Denied) as denied:
                    caller("Bearer " + jwt.encode({**claims, **changed}, key, algorithm="RS256"))
                self.assertEqual(denied.exception.status, status)

    def test_anonymous_and_bad_request(self):
        self.assertEqual(app.test_client().get("/items/one").status_code, 401)
        with patch("function_app.caller", return_value="owner"):
            self.assertEqual(function_app.coordinate(request("PUT", {}, "invalid")).status_code, 400)
            self.assertEqual(function_app.coordinate(request("PUT", {"value": 3}, str(uuid4()))).status_code, 400)

    def test_commit_acknowledgment_states(self):
        operation = str(uuid4())
        with patch("function_app.caller", return_value="owner"), patch("function_app.catalog") as factory:
            for cache_revision, status in [(None, 202), (3, 200)]:
                factory.return_value.write.return_value = (2, cache_revision)
                answer = function_app.coordinate(request("PUT", {"value":"test"}, operation))
                self.assertEqual(answer.status_code, status)
                body = json.loads(answer.get_body())
                self.assertEqual((body["operation"], body["revision"]), (operation, 2))
                self.assertEqual(body.get("cacheRevision"), cache_revision)

    def test_web_forwards_identity_and_pending(self):
        operation = str(uuid4())
        with patch("api.caller", return_value="owner"), patch.dict(os.environ, COORDINATOR_URL="https://worker"), patch("api.requests.request") as send:
            send.return_value = Mock(content=b'{"status":"pending"}', status_code=202)
            answer = app.test_client().put("/items/one", json={"value":"x"}, headers={"Authorization":"Bearer signed", "Idempotency-Key":operation})
            self.assertEqual(answer.status_code, 202)
            args, kwargs = send.call_args
            self.assertEqual(args, ("PUT", "https://worker/api/items/one"))
            self.assertEqual(kwargs["headers"]["Authorization"], "Bearer signed")
            self.assertEqual(kwargs["headers"]["Idempotency-Key"], operation)
            self.assertFalse(kwargs["allow_redirects"])


@unittest.skipUnless(os.environ.get("WT_TEST_TDS_PORT") and os.environ.get("WT_TEST_REDIS_PORT"),
                     "Supply both loopback service ports for integration.")
class Integration(unittest.TestCase):
    @classmethod
    def connect(cls, database):
        return pytds.connect("127.0.0.1", port=int(os.environ["WT_TEST_TDS_PORT"]), database=database,
                             user=os.environ["WT_TEST_SQL_USER"], password=os.environ["WT_TEST_SQL_PASSWORD"],
                             timeout=8, login_timeout=4, autocommit=database=="master")

    @classmethod
    def setUpClass(cls):
        cls.database = "wt" + uuid4().hex[:16]
        with cls.connect("master") as conn:
            conn.cursor().execute("CREATE DATABASE " + cls.database)
        cls.addClassCleanup(cls.drop_fixture)
        with cls.connect(cls.database) as conn:
            for batch in (APP / "schema.sql").read_text(encoding="utf-8").split("\nGO"):
                if batch.strip():
                    conn.cursor().execute(batch)
            conn.commit()
        cls.redis = Redis(host="127.0.0.1",port=int(os.environ["WT_TEST_REDIS_PORT"]),decode_responses=True)
        cls.addClassCleanup(cls.redis.close)

    @classmethod
    def drop_fixture(cls):
        with cls.connect("master") as conn:
            conn.cursor().execute("DROP DATABASE " + cls.database)

    def setUp(self):
        self.key = item_key("synthetic-user", uuid4().hex)
        self.workflow = Catalog(lambda: self.connect(self.database), lambda: self.redis)
        self.cmd = str(uuid4())
        self.addCleanup(self.redis.delete, "wt:" + self.key)

    def pending(self):
        with self.workflow.transaction() as cur:
            cur.execute("SELECT COUNT(*) FROM dbo.WtCommand WHERE ItemKey=%s AND Pending=1", (self.key,))
            return cur.fetchone()[0]

    def test_write_through_idempotence_and_hit(self):
        self.assertEqual(self.workflow.write(self.key, self.cmd, "α"), (1, 1))
        with patch.object(self.workflow, "database", side_effect=RuntimeError("hit should avoid SQL")):
            self.assertEqual(self.workflow.read(self.key), (1, "α"))
        self.assertGreater(self.redis.ttl("wt:" + self.key), 0)
        self.assertEqual(self.workflow.write(self.key, self.cmd, "α"), (1, 1))
        with self.assertRaises(Conflict):
            self.workflow.write(self.key, self.cmd, "different")
        self.assertEqual(self.pending(), 0)

    def test_atomic_rollback_between_item_and_intent(self):
        original = self.workflow.transaction
        @contextmanager
        def fail_on_intent(key):
            with original(key) as cur:
                wrapped = Mock(wraps=cur)
                def execute(query, params):
                    if "INSERT dbo.WtCommand" in query:
                        raise RuntimeError("Injected failure before durable intent.")
                    return cur.execute(query, params)
                wrapped.execute.side_effect = execute
                yield wrapped
        with patch.object(self.workflow, "transaction", fail_on_intent), self.assertRaises(RuntimeError):
            self.workflow.commit(self.key, self.cmd, "not committed")
        self.assertIsNone(self.workflow.read(self.key))
        self.assertEqual(self.pending(), 0)

    def test_outage_and_repair(self):
        self.workflow.write(self.key, self.cmd, "old")
        original_cache = self.workflow.cache
        with patch.object(self.workflow, "cache", side_effect=RedisUnavailable("offline")):
            self.assertEqual(self.workflow.write(self.key, str(uuid4()), "new"), (2, None))
            self.assertEqual(self.workflow.read(self.key), (2, "new"))
        self.assertEqual(self.pending(), 1)
        # A client with the committed version can bypass an earlier, still-resident hit.
        self.assertEqual(self.workflow.read(self.key), (1, "old"))
        self.assertEqual(self.workflow.read(self.key, minimum=2), (2, "new"))
        worker = Catalog(self.workflow.database, original_cache)
        self.assertGreaterEqual(worker.repair(), 1)
        self.assertEqual(self.pending(), 0)

    def test_late_replay_after_eviction_and_delete(self):
        self.workflow.commit(self.key, self.cmd, "old")
        self.assertEqual(self.workflow.write(self.key, str(uuid4()), "new"), (2, 2))
        self.redis.delete("wt:" + self.key)
        self.assertEqual(self.workflow.write(self.key, self.cmd, "old"), (1, 2))
        self.assertEqual(self.workflow.read(self.key), (2, "new"))
        self.assertEqual(self.workflow.write(self.key, str(uuid4()), None), (3, 3))
        delayed = self.redis.eval(PUBLISH, 1, "wt:" + self.key, 2, json.dumps("new"), 60)
        self.assertEqual(delayed, 3)
        self.assertEqual(self.workflow.read(self.key), (3, None))

    def test_lost_ack_and_concurrent_mutations(self):
        real = self.redis
        class LostAck:
            def eval(_, *args):
                real.eval(*args)
                raise RedisUnavailable("lost response after server accepted publish")
        with patch.object(self.workflow, "cache", return_value=LostAck()):
            self.assertEqual(self.workflow.write(self.key, self.cmd, "one"), (1, None))
        self.assertEqual(self.pending(), 1)
        self.assertEqual(self.workflow.write(self.key, self.cmd, "one"), (1, 1))
        def write(value):
            return self.workflow.write(self.key, str(uuid4()), value)[0], value
        with ThreadPoolExecutor(max_workers=2) as workers:
            results = list(workers.map(write, ("two", "three")))
        self.assertEqual(sorted(r for r, _ in results), [2, 3])
        self.assertEqual(self.workflow.read(self.key), max(results))
        with self.assertRaises(Conflict):
            self.workflow.read(self.key, minimum=4)

    def test_slow_miss_fill_cannot_overwrite_a_completed_write(self):
        self.workflow.write(self.key, self.cmd, "old")
        self.redis.delete("wt:" + self.key)
        fill_started, allow_fill, write_started = Event(), Event(), Event()
        reader = Catalog(self.workflow.database, self.workflow.cache)
        publish = reader.publish
        def delayed_fill(key, row):
            fill_started.set()
            if not allow_fill.wait(6):
                raise RuntimeError("Test reader timed out")
            return publish(key, row)
        def write():
            write_started.set()
            return self.workflow.write(self.key, str(uuid4()), "new")
        with patch.object(reader, "publish", delayed_fill), ThreadPoolExecutor(max_workers=2) as pool:
            stale = pool.submit(reader.read, self.key)
            self.assertTrue(fill_started.wait(5))
            recent = pool.submit(write)
            self.assertTrue(write_started.wait(5))
            allow_fill.set()
            self.assertEqual(stale.result(), (1, "old"))
            self.assertEqual(recent.result(), (2, 2))
        self.assertEqual(self.workflow.read(self.key), (2, "new"))


if __name__ == "__main__":
    unittest.main()
