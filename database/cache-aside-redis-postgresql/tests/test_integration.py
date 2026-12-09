"""Run against dedicated loopback PostgreSQL and Redis fixtures using the README commands."""
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
from threading import Event
import sys
import time
import unittest
from unittest.mock import Mock, patch
from urllib.parse import urlsplit
from uuid import uuid4

from azure.core.exceptions import ClientAuthenticationError
import psycopg
from psycopg import sql
from redis import Redis
from redis.auth.err import InvalidTokenSchemaErr, TokenRenewalErr
from redis_entraid.cred_provider import create_from_default_azure_credential
from redis.exceptions import ConnectionError as RedisUnavailable

APP = Path(__file__).resolve().parents[1] / "app"
sys.path.insert(0, str(APP))
from workflow import Catalog, key

PG = os.getenv("TEST_POSTGRES_URL")
REDIS = os.getenv("TEST_REDIS_URL")


@unittest.skipUnless(PG and REDIS, "Set both loopback fixture URLs to run integration tests")
class IntegrationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if any(urlsplit(url).hostname not in {"localhost", "127.0.0.1", "::1"} for url in (PG, REDIS)):
            raise ValueError("Integration tests require loopback fixtures")
        cls.schema = "cachetest_" + uuid4().hex
        with psycopg.connect(PG) as conn:
            conn.execute(sql.SQL("CREATE SCHEMA {}").format(sql.Identifier(cls.schema)))
        cls.addClassCleanup(cls.drop_schema)
        with cls.database() as conn:
            conn.execute((APP / "schema.sql").read_text())
        cls.redis = Redis.from_url(REDIS, decode_responses=True, socket_timeout=1)
        cls.addClassCleanup(cls.redis.close)

    @classmethod
    def database(cls):
        return psycopg.connect(PG, options="-c search_path=" + cls.schema)

    @classmethod
    def drop_schema(cls):
        with psycopg.connect(PG) as conn:
            conn.execute(sql.SQL("DROP SCHEMA {} CASCADE").format(sql.Identifier(cls.schema)))

    def setUp(self):
        self.owner = uuid4().hex
        self.k = key(self.owner, "item")
        self.addCleanup(self.redis.delete, self.k)
        self.store = Catalog(self.database, lambda: self.redis, ttl=60)

    def test_miss_hit_expiry_isolation_and_delete(self):
        self.store.ttl = 1
        self.store.write(self.owner, "item", "old")
        self.assertEqual(self.store.read(self.owner, "item"), "old")
        self.assertGreater(self.redis.pttl(self.k), 0)
        self.assertEqual(Catalog(Mock(side_effect=AssertionError("unexpected PostgreSQL read")),
                                 lambda: self.redis).read(self.owner, "item"), "old")
        self.assertIsNone(self.store.read(uuid4().hex, "item"))
        deadline = time.monotonic() + 3
        while self.redis.exists(self.k) and time.monotonic() < deadline:
            time.sleep(0.05)
        self.assertFalse(self.redis.exists(self.k))
        self.assertEqual(self.store.read(self.owner, "item"), "old")
        self.store.write(self.owner, "item", "new")
        self.assertIsNone(self.redis.get(self.k))
        self.assertEqual(self.store.read(self.owner, "item"), "new")
        self.store.write(self.owner, "item", None)
        self.assertIsNone(self.store.read(self.owner, "item"))

    def test_failed_commit_preserves_cache(self):
        self.store.write(self.owner, "item", "good")
        self.assertEqual(self.store.read(self.owner, "item"), "good")
        # PostgreSQL text rejects embedded NUL before the transaction can commit.
        with self.assertRaises(psycopg.Error):
            self.store.write(self.owner, "item", "bad\0value")
        self.assertEqual(self.redis.get(self.k), "good")
        with self.database() as conn:
            self.assertEqual(conn.execute("SELECT value FROM cache_items WHERE owner_id=%s",
                                          (self.owner,)).fetchone(), ("good",))

    def test_offline_cache_recovery_after_process_restart(self):
        self.store.write(self.owner, "item", "old")
        self.assertEqual(self.store.read(self.owner, "item"), "old")
        down = Mock(side_effect=RedisUnavailable("fixture outage"))
        failed = Catalog(self.database, down)
        failed.write(self.owner, "item", "new")
        self.assertEqual(self.redis.get(self.k), "old")
        self.assertEqual(failed.read(self.owner, "item"), "new")
        self.assertEqual(failed.read(self.owner, "item"), "new")
        self.assertEqual(down.call_count, 3)  # Two DEL attempts, one failed GET, then bypass.
        self.assertEqual(self.store.replay(100), 1)
        self.assertEqual(self.store.replay(100), 0)
        self.assertIsNone(self.redis.get(self.k))
        self.assertEqual(self.store.read(self.owner, "item"), "new")

    def test_fill_failure_returns_authoritative_value(self):
        self.store.write(self.owner, "item", "source")
        broken = Mock(wraps=self.redis)
        broken.set.side_effect = RedisUnavailable("write unavailable")
        self.assertEqual(Catalog(self.database, lambda: broken).read(self.owner, "item"), "source")
        self.assertIsNone(self.redis.get(self.k))

    def test_redis_entra_token_request_failure_bypasses_cache(self):
        self.store.write(self.owner, "item", "source")
        provider = create_from_default_azure_credential(("https://redis.azure.com/.default",))
        broken = Mock(wraps=self.redis)
        broken.get.side_effect = lambda _: provider.get_credentials()
        store = Catalog(self.database, lambda: broken)
        with patch("azure.identity.DefaultAzureCredential.get_token",
                   side_effect=ClientAuthenticationError("synthetic Redis token outage")):
            self.assertEqual(store.read(self.owner, "item"), "source")
            self.assertEqual(store.read(self.owner, "item"), "source")
        broken.get.assert_called_once_with(self.k)
        self.assertIsNone(self.redis.get(self.k))

    def test_redis_entra_fill_failure_returns_source(self):
        self.store.write(self.owner, "item", "source")
        broken = Mock(wraps=self.redis)
        broken.set.side_effect = InvalidTokenSchemaErr(["oid"])
        self.assertEqual(Catalog(self.database, lambda: broken).read(self.owner, "item"), "source")
        broken.set.assert_called_once()
        self.assertIsNone(self.redis.get(self.k))

    def test_redis_entra_delete_failure_preserves_commit_and_pending_row(self):
        self.store.write(self.owner, "item", "before")
        self.assertEqual(self.store.read(self.owner, "item"), "before")
        broken = Mock(wraps=self.redis)
        broken.delete.side_effect = TokenRenewalErr("synthetic token renewal failure")
        failed = Catalog(self.database, lambda: broken)
        failed.write(self.owner, "item", "after")
        self.assertEqual(broken.delete.call_count, 2)
        self.assertEqual(self.redis.get(self.k), "before")
        with self.database() as conn:
            self.assertEqual(conn.execute("SELECT value FROM cache_items WHERE owner_id=%s AND item_id='item'",
                                          (self.owner,)).fetchone(), ("after",))
            self.assertIsNotNone(conn.execute("SELECT 1 FROM cache_invalidations WHERE owner_id=%s AND item_id='item'",
                                              (self.owner,)).fetchone())
        self.assertEqual(self.store.replay(100), 1)
        self.assertEqual(self.store.replay(100), 0)
        self.assertEqual(self.store.read(self.owner, "item"), "after")

    def test_concurrent_fill_and_committed_write(self):
        self.store.write(self.owner, "item", "before")
        started, release = Event(), Event()
        delayed = Mock(wraps=self.redis)

        def fill(*args, **kw):
            started.set()
            if not release.wait(5):
                raise TimeoutError("test did not release fill")
            return self.redis.set(*args, **kw)

        delayed.set.side_effect = fill
        slow = Catalog(self.database, lambda: delayed)
        with ThreadPoolExecutor(max_workers=2) as pool:
            read = pool.submit(slow.read, self.owner, "item")
            self.assertTrue(started.wait(3))
            write = pool.submit(self.store.write, self.owner, "item", "after")
            release.set()
            self.assertEqual(read.result(timeout=5), "before")
            write.result(timeout=5)
        self.assertIsNone(self.redis.get(self.k))
        self.assertEqual(self.store.read(self.owner, "item"), "after")

    def test_api_with_live_datastores(self):
        import api
        client = api.app.test_client()
        with patch.object(api, "caller", return_value=self.owner), patch.object(api, "catalog", self.store):
            self.assertEqual(client.put("/items/item", json={"value": "demo"}).status_code, 204)
            self.assertEqual(client.get("/items/item").json, {"value": "demo"})
            self.assertEqual(self.redis.get(self.k), "demo")
            self.assertEqual(client.delete("/items/item").status_code, 204)
            self.assertEqual(client.get("/items/item").status_code, 404)
