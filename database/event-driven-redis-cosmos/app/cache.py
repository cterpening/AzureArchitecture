"""Shared serialization and atomic update for change-feed events and cache fills."""
import hashlib
import json
import logging
import time
from datetime import datetime, timezone

from redis.auth.err import InvalidTokenSchemaErr, RequestTokenErr, TokenRenewalErr
from redis.exceptions import ConnectionError, TimeoutError, RedisError

TTL_SECONDS = 300
MAX_VERSION = 2**53 - 1
CACHE_ERRORS = (RedisError, RequestTokenErr, TokenRenewalErr, InvalidTokenSchemaErr)

# Both keys share a Redis Cluster slot. The fence has no expiration.
# Equal-version authoritative reads may refill a missing value after TTL/eviction.
UPDATE = """
local seen = redis.call('GET', KEYS[1])
if seen then
  if ARGV[1] < seen then return 0 end
  if ARGV[1] == seen then
    if ARGV[4] ~= 'fill' or redis.call('EXISTS', KEYS[2]) == 1 then return 0 end
  end
end
redis.call('SET', KEYS[1], ARGV[1])
redis.call('SET', KEYS[2], ARGV[2], 'EX', ARGV[3])
return 1
"""


def item_digest(tenant, item_id):
    encoded = json.dumps([tenant, item_id], ensure_ascii=False, separators=(",", ":")).encode()
    return hashlib.sha256(encoded).hexdigest()


def keys(tenant, item_id):
    stem = "items:v1:{" + item_digest(tenant, item_id) + "}"
    return stem + ":version", stem + ":value"


def apply(cache, item, *, fill=False):
    version = item["version"]
    if type(version) is not int or not 1 <= version <= MAX_VERSION:
        raise ValueError("Source version must be a positive safe integer")
    if type(item.get("isDeleted")) is not bool:
        raise ValueError("Source isDeleted must be a boolean")
    payload = {"version": version, "isDeleted": item["isDeleted"]}
    if not payload["isDeleted"]:
        payload["value"] = item["value"]
    return cache.eval(UPDATE, 2, *keys(item["tenantId"], item["id"]), f"{version:016d}",
                      json.dumps(payload, allow_nan=False), TTL_SECONDS, "fill" if fill else "event")


def refresh(cache_factory, item, record_failure, sleep=time.sleep):
    """Complete only after success or durable transfer of the failed update."""
    first_attempt = datetime.now(timezone.utc).isoformat()
    for attempt in range(1, 4):
        try:
            updated = apply(cache_factory(), item)
            lag = max(0, int(time.time()) - item["_ts"]) if "_ts" in item else None
            logging.info("cache_feed_result=%s retry_count=%d lag_seconds=%s",
                         "updated" if updated else "duplicate_or_older", attempt - 1, lag)
            return updated
        except CACHE_ERRORS as error:
            if isinstance(error, (ConnectionError, TimeoutError, RequestTokenErr, TokenRenewalErr)) and attempt < 3:
                sleep(0.1 * 2 ** (attempt - 1))
                continue
            record_failure({
                "id": item_digest(item["tenantId"], item["id"]) + "-" + str(item["version"]),
                "tenantId": item["tenantId"], "sourceId": item["id"], "version": item["version"],
                "operation": "tombstone" if item["isDeleted"] else "update", "attempts": attempt,
                "error": type(error).__name__, "firstAttempt": first_attempt,
                "lastAttempt": datetime.now(timezone.utc).isoformat(), "resolved": False,
            })
            logging.warning("cache_feed_result=repair_queued error=%s attempts=%d", type(error).__name__, attempt)
            return None
