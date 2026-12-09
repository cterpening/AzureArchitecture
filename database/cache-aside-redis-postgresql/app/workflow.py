"""Cache-aside reads and transactional, recoverable invalidation."""
from contextlib import contextmanager
from hashlib import sha256
import logging
import random
from threading import BoundedSemaphore
import time

from azure.core.exceptions import AzureError
import psycopg
from redis.auth.err import InvalidTokenSchemaErr, RequestTokenErr, TokenRenewalErr
from redis.exceptions import RedisError

log = logging.getLogger(__name__)
CACHE_ERRORS = (RedisError, AzureError, RequestTokenErr, TokenRenewalErr, InvalidTokenSchemaErr)
DB_ERRORS = (psycopg.Error, AzureError)


def key(owner, item):
    digest = sha256((owner + "\0" + item).encode()).hexdigest()
    return "catalog:v1:" + digest


class Busy(Exception):
    """The worker has reached its database fallback limit."""


class Catalog:
    def __init__(self, database, cache, ttl=60, clock=time.monotonic):
        if not 1 <= ttl <= 3600:
            raise ValueError("CACHE_TTL must be between 1 and 3600 seconds")
        self.database = database
        self.cache = cache
        self.ttl = ttl
        self.clock = clock
        self.retry_after = 0.0
        self.connections = BoundedSemaphore(4)

    @contextmanager
    def transaction(self, owner, item):
        if not self.connections.acquire(blocking=False):
            raise Busy()
        try:
            with self.database() as conn:
                # A miss fills Redis while holding the same transaction lock as writers
                # and replayers. An old read cannot refill the cache after a newer DEL.
                conn.execute("SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))", (key(owner, item),))
                yield conn
        finally:
            self.connections.release()

    def read(self, owner, item):
        name = key(owner, item)
        available = self.clock() >= self.retry_after
        if available:
            try:
                value = self.cache().get(name)
                if value is not None:
                    log.info("cache_read=hit")
                    return value
            except CACHE_ERRORS:
                self.retry_after = self.clock() + 3
                available = False
        log.info("cache_read=%s", "miss" if available else "bypass")
        with self.transaction(owner, item) as conn:
            row = conn.execute("SELECT value FROM cache_items WHERE owner_id=%s AND item_id=%s",
                               (owner, item)).fetchone()
            if row is None:
                return None
            if available:
                try:
                    # Shorten, rather than extend, the maximum stale interval.
                    expiry = self.ttl - random.randint(0, self.ttl // 10)
                    self.cache().set(name, row[0], ex=expiry)
                except CACHE_ERRORS:
                    self.retry_after = self.clock() + 3
                    log.warning("cache_fill=failed")
            return row[0]

    def write(self, owner, item, value):
        with self.transaction(owner, item) as conn:
            if value is None:
                conn.execute("DELETE FROM cache_items WHERE owner_id=%s AND item_id=%s", (owner, item))
            else:
                conn.execute("""INSERT INTO cache_items VALUES (%s, %s, %s)
                             ON CONFLICT (owner_id, item_id) DO UPDATE SET value=EXCLUDED.value""",
                             (owner, item, value))
            conn.execute("INSERT INTO cache_invalidations VALUES (%s, %s) ON CONFLICT DO NOTHING",
                         (owner, item))
        # The authoritative commit above succeeded. Leave the row for replay if
        # Redis, the database or this process fails before acknowledgement.
        for attempt in range(2):
            try:
                self.flush(owner, item)
                return
            except (*CACHE_ERRORS, psycopg.Error, Busy):
                if attempt == 0:
                    time.sleep(0.05)
        log.warning("cache_invalidation=pending")

    def flush(self, owner, item):
        with self.transaction(owner, item) as conn:
            pending = conn.execute("SELECT 1 FROM cache_invalidations WHERE owner_id=%s AND item_id=%s",
                                   (owner, item)).fetchone()
            if pending:
                self.cache().delete(key(owner, item))
                conn.execute("DELETE FROM cache_invalidations WHERE owner_id=%s AND item_id=%s",
                             (owner, item))

    def replay(self, limit):
        with self.database() as conn:
            rows = conn.execute("""SELECT owner_id, item_id FROM cache_invalidations
                                ORDER BY owner_id, item_id LIMIT %s""", (limit,)).fetchall()
        for owner, item in rows:
            self.flush(owner, item)
        return len(rows)
