"""SQL commit, synchronous Redis publication, and idempotent recovery."""
from contextlib import contextmanager
from hashlib import sha256
import json
import logging
import re
from uuid import UUID

from azure.core.exceptions import AzureError
import pytds
from redis.auth.err import InvalidTokenSchemaErr, RequestTokenErr, TokenRenewalErr
from redis.exceptions import RedisError

CACHE_ERRORS = (RedisError, AzureError, RequestTokenErr, TokenRenewalErr, InvalidTokenSchemaErr)
DB_ERRORS = (pytds.Error, OSError, AzureError)
LOG = logging.getLogger(__name__)
MAX_VERSION = 2_147_483_647

# A delayed Redis request cannot overwrite a newer resident revision.
PUBLISH = """
local prior = redis.call('HMGET', KEYS[1], 'revision', 'value')
if prior[1] then
  local n = tonumber(prior[1])
  if n > tonumber(ARGV[1]) then return n end
  if n == tonumber(ARGV[1]) and prior[2] ~= ARGV[2] then
    return redis.error_reply('different payload for the same revision')
  end
end
redis.call('HSET', KEYS[1], 'revision', ARGV[1], 'value', ARGV[2])
redis.call('EXPIRE', KEYS[1], ARGV[3])
return tonumber(ARGV[1])
"""


class Conflict(ValueError):
    pass


def item_key(owner, item):
    if not re.fullmatch(r"[A-Za-z0-9_-]{1,80}", item):
        raise ValueError("Use an item ID of 1–80 ASCII letters, digits, hyphens or underscores.")
    return sha256((owner + "\0" + item).encode()).hexdigest()


def command_id(raw):
    try:
        return str(UUID(raw))
    except (ValueError, AttributeError, TypeError) as exc:
        raise ValueError("Supply a UUID in Idempotency-Key.") from exc


class Catalog:
    def __init__(self, database, cache, ttl=60):
        if not 1 <= ttl <= 3600:
            raise ValueError("Cache TTL must be 1–3600 seconds.")
        self.database = database
        self.cache = cache
        self.ttl = ttl

    @contextmanager
    def transaction(self, key=None):
        with self.database() as conn:
            try:
                with conn.cursor() as cursor:
                    if key is not None:
                        # Every fill, write and repair holds the same durable gate for this item.
                        # Updating a precreated bucket also serializes previously absent items.
                        cursor.execute("UPDATE dbo.WtGate SET Ticket = 1 - Ticket WHERE Bucket = %s",
                                       (int(key[:2], 16) % 64,))
                        if cursor.rowcount != 1:
                            raise RuntimeError("Missing gate. Bootstrap the database before serving traffic.")
                    yield cursor
                conn.commit()
            except Exception:
                conn.rollback()
                raise

    @staticmethod
    def current(cursor, key):
        cursor.execute("SELECT Revision, ItemValue FROM dbo.WtItem WHERE ItemKey = %s", (key,))
        return cursor.fetchone()

    def publish(self, key, row):
        revision, value = row
        cached = self.cache().eval(PUBLISH, 1, "wt:" + key, revision, json.dumps(value), self.ttl)
        if cached != revision:
            raise Conflict("Redis is ahead of the authoritative SQL row.")

    def read(self, key, minimum=0):
        if not 0 <= minimum <= MAX_VERSION:
            raise ValueError("Invalid minimum revision.")
        try:
            rev, value = self.cache().hmget("wt:" + key, ["revision", "value"])
            if rev is not None and int(rev) >= minimum:
                return int(rev), json.loads(value)
        except CACHE_ERRORS:
            LOG.warning("Cache read unavailable. Reading SQL.")
        with self.transaction(key) as cursor:
            row = self.current(cursor, key)
            if (row[0] if row else 0) < minimum:
                raise Conflict("Requested revision is ahead of the authoritative row.")
            if row:
                try:
                    self.publish(key, row)
                except CACHE_ERRORS:
                    LOG.warning("Cache fill unavailable. Returning committed SQL data.")
            return row

    def commit(self, key, request_id, value):
        if value is not None and (not isinstance(value, str) or len(value.encode("utf-16-le")) > 2048):
            raise ValueError("Supply a string that fits nvarchar(1024).")
        request_id = command_id(request_id)
        digest = sha256(json.dumps(value).encode()).hexdigest()
        with self.transaction(key) as cur:
            cur.execute("SELECT PayloadHash, Revision FROM dbo.WtCommand WHERE ItemKey = %s AND CommandId = %s",
                        (key, request_id))
            prior_command = cur.fetchone()
            if prior_command:
                if prior_command[0] != digest:
                    raise Conflict("This command ID already belongs to a different payload.")
                return prior_command[1]
            prior = self.current(cur, key)
            revision = prior[0] + 1 if prior else 1
            if revision > MAX_VERSION:
                raise Conflict("This item's version range is exhausted.")
            if prior:
                cur.execute("UPDATE dbo.WtItem SET Revision=%s, ItemValue=%s WHERE ItemKey=%s", (revision, value, key))
            else:
                cur.execute("INSERT dbo.WtItem (ItemKey, Revision, ItemValue) VALUES (%s,%s,%s)", (key, revision, value))
            cur.execute("INSERT dbo.WtCommand (ItemKey, CommandId, PayloadHash, Revision, Pending) VALUES (%s,%s,%s,%s,1)",
                        (key, request_id, digest, revision))
            return revision

    def synchronize(self, key):
        # Re-read under the gate, including on replay after TTL expiration or eviction.
        with self.transaction(key) as cur:
            row = self.current(cur, key)
            if row is None:
                raise Conflict("A committed intent has no authoritative row.")
            self.publish(key, row)
            cur.execute("UPDATE dbo.WtCommand SET Pending=0 WHERE ItemKey=%s AND Revision<=%s AND Pending=1",
                        (key, row[0]))
            return row[0]

    def write(self, key, request_id, value):
        revision = self.commit(key, request_id, value)
        try:
            return revision, self.synchronize(key)
        except (*CACHE_ERRORS, *DB_ERRORS, Conflict):
            LOG.warning("Write committed with cache synchronization pending.")
            return revision, None

    def repair(self):
        with self.transaction() as cur:
            cur.execute("SELECT TOP (25) ItemKey FROM dbo.WtCommand WHERE Pending=1 GROUP BY ItemKey ORDER BY MIN(LastAttempt), ItemKey")
            pending = [r[0] for r in cur.fetchall()]
        repaired = 0
        for key in pending:
            with self.transaction(key) as cur:
                cur.execute("UPDATE dbo.WtCommand SET LastAttempt=SYSUTCDATETIME() WHERE ItemKey=%s AND Pending=1", (key,))
            try:
                self.synchronize(key)
                repaired += 1
            except (*CACHE_ERRORS, *DB_ERRORS, Conflict):
                LOG.warning("Cache repair deferred.")
        return repaired
