"""Exercise the actual Lua via a local Redis-compatible server and the real SDK binding."""
import json
import sys
import time
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from unittest.mock import Mock, patch

import fakeredis
import jwt
from azure.core import MatchConditions
from azure.cosmos.exceptions import CosmosAccessConditionFailedError, CosmosResourceExistsError, CosmosResourceNotFoundError
from cryptography.hazmat.primitives.asymmetric import rsa
from redis.auth.err import RequestTokenErr
from redis.exceptions import ConnectionError

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "app"))
import api
import function_app
from cache import MAX_VERSION, apply, keys, refresh
from replay import replay


def item(v, deleted=False, tenant="tenant-a"):
    d = {"tenantId": tenant, "id": "sku1", "version": v, "isDeleted": deleted}
    if not deleted:
        d["value"] = {"name": f"product {v}"}
    return d


class CacheContract(unittest.TestCase):
    def setUp(self):
        self.redis = fakeredis.FakeRedis(decode_responses=True)
        self.fence, self.value = keys("tenant-a", "sku1")

    def test_atomic_out_of_order_and_duplicate(self):
        versions = [1, 8, 2, 8, 3, 6, 4, 5, 7] * 2
        with ThreadPoolExecutor(6) as pool:
            list(pool.map(lambda v: apply(self.redis, item(v)), versions))
        self.assertEqual(json.loads(self.redis.get(self.value))["version"], 8)
        self.redis.expire(self.value, 80)
        self.assertEqual(apply(self.redis, item(8)), 0)
        self.assertLessEqual(self.redis.ttl(self.value), 80)
        self.assertEqual(self.redis.ttl(self.fence), -1)

    def test_deleted_value_cannot_be_resurrected_by_old_fill_or_replay(self):
        apply(self.redis, item(1))
        apply(self.redis, item(2, True))
        self.assertTrue(json.loads(self.redis.get(self.value))["isDeleted"])
        self.redis.delete(self.value)
        self.assertEqual(apply(self.redis, item(1), fill=True), 0)
        self.assertEqual(apply(self.redis, item(1)), 0)
        self.assertIsNone(self.redis.get(self.value))
        self.assertEqual(apply(self.redis, item(2, True), fill=True), 1)
        self.assertTrue(json.loads(self.redis.get(self.value))["isDeleted"])
        self.assertEqual(apply(self.redis, item(3)), 1)
        self.assertFalse(json.loads(self.redis.get(self.value))["isDeleted"])

    def test_full_numeric_range_and_key_scope(self):
        apply(self.redis, item(MAX_VERSION))
        self.assertEqual(apply(self.redis, item(MAX_VERSION - 1)), 0)
        self.assertEqual(apply(self.redis, item(1, tenant="tenant-b")), 1)
        self.assertNotEqual(keys("a:b", "c"), keys("a", "b:c"))
        for bad in [MAX_VERSION + 1, 0, True, "17"]:
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                apply(self.redis, item(bad))

    def test_retry_then_success_and_durable_exhaustion(self):
        failing = Mock(side_effect=[ConnectionError(), ConnectionError(), self.redis])
        record, sleep = Mock(), Mock()
        self.assertEqual(refresh(failing, item(2), record, sleep), 1)
        self.assertEqual([args.args[0] for args in sleep.call_args_list], [0.1, 0.2])
        record.assert_not_called()
        offline = Mock(side_effect=ConnectionError())
        refresh(offline, item(2, True), record, sleep)
        first = record.call_args.args[0]
        refresh(offline, item(2, True), record, sleep)
        self.assertEqual(first["id"], record.call_args.args[0]["id"])
        self.assertEqual((first["sourceId"], first["attempts"], first["operation"]), ("sku1", 3, "tombstone"))
        with self.assertRaises(RuntimeError):
            refresh(offline, item(2), Mock(side_effect=RuntimeError("store unavailable")), sleep)

    def test_replay_compares_current_source_and_only_then_resolves(self):
        rec = {"id": "failure", "sourceId": "sku1", "tenantId": "tenant-a", "version": 4, "_etag": "tag"}
        failures = Mock()
        failures.query_items.return_value = [rec]
        source = Mock()
        source.read_item.return_value = item(5, True)
        apply(self.redis, item(7))
        replay(failures, source, self.redis)
        self.assertEqual(json.loads(self.redis.get(self.value))["version"], 7)
        self.assertEqual(failures.patch_item.call_args.kwargs["etag"], "tag")
        failures.patch_item.reset_mock()
        source.read_item.return_value = item(3)
        with self.assertRaises(RuntimeError):
            replay(failures, source, self.redis)
        failures.patch_item.assert_not_called()
        source.read_item.return_value = item(6)
        offline = Mock()
        offline.eval.side_effect = ConnectionError()
        with self.assertRaises(ConnectionError):
            replay(failures, source, offline)
        failures.patch_item.assert_not_called()

    def test_durable_duplicate_does_not_reopen_a_resolved_failure(self):
        with patch.object(function_app, "database") as db:
            failures = db.return_value.get_container_client.return_value
            failures.create_item.side_effect = CosmosResourceExistsError()
            function_app.record_failure({"id": "same-version"})
            failures.create_item.assert_called_once_with({"id": "same-version"})
            failures.upsert_item.assert_not_called()

    def test_cache_aside_read_and_circuit_breaker(self):
        items = Mock()
        items.read_item.return_value = item(3)
        clock = Mock(return_value=10)
        reader = api.CacheReader(clock)
        self.assertEqual(reader.read(items, lambda: self.redis, "tenant-a", "sku1")["value"], item(3)["value"])
        reader.read(items, lambda: self.redis, "tenant-a", "sku1")
        self.assertEqual(items.read_item.call_count, 1)
        offline = Mock(side_effect=ConnectionError())
        reader.read(items, offline, "tenant-a", "sku1")
        reader.read(items, offline, "tenant-a", "sku1")
        self.assertEqual(offline.call_count, 1)
        clock.return_value = 16
        reader.read(items, offline, "tenant-a", "sku1")
        self.assertEqual(offline.call_count, 2)

    def test_cache_token_outage_bypasses_reads_and_records_feed_updates(self):
        token_failure = Mock(side_effect=RequestTokenErr("Redis token unavailable"))
        source = Mock()
        source.read_item.return_value = item(4)
        self.assertEqual(api.CacheReader().read(source, token_failure, "tenant-a", "sku1")["version"], 4)
        token_failure.reset_mock()
        repair = Mock()
        refresh(token_failure, item(4), repair, Mock())
        self.assertEqual(token_failure.call_count, 3)
        self.assertEqual(repair.call_args.args[0]["error"], "RequestTokenErr")

    def test_compare_and_swap_reloads_after_a_competing_write(self):
        items = Mock()
        items.read_item.side_effect = [dict(item(4), _etag="old"), dict(item(5), _etag="new")]
        items.replace_item.side_effect = [CosmosAccessConditionFailedError(), item(6, True)]
        self.assertEqual(api.committed_write(items, "tenant-a", "sku1", None, True)["version"], 6)
        args = items.replace_item.call_args
        self.assertEqual(args.kwargs, {"etag": "new", "match_condition": MatchConditions.IfNotModified})
        self.assertTrue(args.args[1]["isDeleted"])
        self.assertNotIn("value", args.args[1])

    def test_source_writes_do_not_contact_redis(self):
        items = Mock()
        items.read_item.side_effect = CosmosResourceNotFoundError()
        items.create_item.side_effect = lambda value: value
        with patch.object(api, "cache", side_effect=AssertionError("write used Redis")):
            result = api.committed_write(items, "tenant-a", "sku1", 42, False)
        self.assertEqual((result["version"], result["value"]), (1, 42))

    def test_flask_checks_signed_token_role_and_scopes_caller_before_read(self):
        private = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        claims = {"aud": "test-api", "iss": "https://login.microsoftonline.com/tid/v2.0", "tid": "tid",
                  "oid": "person-a", "exp": int(time.time()) + 300, "roles": ["Cache.Items.ReadWrite"]}
        verifier = Mock()
        verifier.get_signing_key_from_jwt.return_value.key = private.public_key()
        request = api.app.test_client()
        with patch.dict("os.environ", {"API_AUDIENCE": "test-api", "TENANT_ID": "tid"}), patch.object(api, "jwks", return_value=verifier), patch.object(api, "database") as db, patch.object(api, "cache", return_value=self.redis):
            self.assertEqual(request.get("/items/sku1").status_code, 401)
            wrong_role = jwt.encode(dict(claims, roles=[]), private, algorithm="RS256")
            self.assertEqual(request.get("/items/sku1", headers={"Authorization": "Bearer " + wrong_role}).status_code, 403)
            db.assert_not_called()
            items = db.return_value.get_container_client.return_value
            items.read_item.return_value = item(1, True, tenant="tid:person-a")
            token = jwt.encode(claims, private, algorithm="RS256")
            self.assertEqual(request.get("/items/sku1", headers={"Authorization": "Bearer " + token}).status_code, 404)
            items.read_item.assert_called_once_with("sku1", partition_key="tid:person-a")

    def test_real_function_sdk_indexes_identity_trigger_and_retry(self):
        indexed, = function_app.app.get_functions()
        binding, = json.loads(indexed.get_function_json())["bindings"]
        self.assertEqual((binding["connection"], binding["containerName"], binding["leaseContainerName"]), ("COSMOS", "items", "leases"))
        retry = indexed.get_settings_dict("retry_policy")
        self.assertEqual((retry["strategy"], retry["max_retry_count"]), ("exponential_backoff", "-1"))


if __name__ == "__main__":
    unittest.main()
