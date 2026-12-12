"""Atomically apply one ordered Kafka record and advance its pilot checkpoint."""
from hashlib import sha256
import json
import sqlite3


def semantic_digest(sequence, operations):
    data = json.dumps([sequence, operations], sort_keys=True, separators=(",", ":")).encode()
    return sha256(data).hexdigest()


class State:
    def __init__(self, file, binding, first_offset=0):
        if first_offset < 0:
            raise ValueError("Expected a nonnegative initial offset.")
        self.db = sqlite3.connect(file, timeout=20, isolation_level=None)
        self.db.executescript("""
            CREATE TABLE IF NOT EXISTS checkpoint (id INTEGER PRIMARY KEY CHECK(id=1), binding TEXT NOT NULL, next_offset INTEGER NOT NULL, seq TEXT);
            CREATE TABLE IF NOT EXISTS delivery (offset INTEGER PRIMARY KEY, digest TEXT NOT NULL);
            CREATE TABLE IF NOT EXISTS receipt (event TEXT PRIMARY KEY, digest TEXT NOT NULL);
            CREATE TABLE IF NOT EXISTS accounts (id TEXT PRIMARY KEY, cents INTEGER NOT NULL);
        """)
        self.db.execute("INSERT OR IGNORE INTO checkpoint VALUES (1,?,?,NULL)",(binding,first_offset))
        if self.db.execute("SELECT binding FROM checkpoint").fetchone()[0] != binding:
            self.db.close()
            raise ValueError("State belongs to another source/task/topic/generation.")

    @property
    def next(self):
        return self.db.execute("SELECT next_offset FROM checkpoint").fetchone()[0]

    def accounts(self):
        return dict(self.db.execute("SELECT id,cents FROM accounts ORDER BY id"))

    def apply(self, offset, raw, parse):
        payload_hash = sha256(raw).hexdigest()
        self.db.execute("BEGIN IMMEDIATE")
        try:
            known = self.db.execute("SELECT digest FROM delivery WHERE offset=?",(offset,)).fetchone()
            if known:
                if known[0] != payload_hash:
                    raise ValueError("A previously observed Kafka offset has different bytes.")
                self.db.commit()
                return "broker-replay"
            if offset != self.next:
                raise ValueError("Unexpected Kafka offset; check retention, topic and start position.")
            event, sequence, ops = parse(json.loads(raw))
            canonical = semantic_digest(sequence, ops)
            earlier = self.db.execute("SELECT digest FROM receipt WHERE event=?",(event,)).fetchone()
            if earlier and earlier[0] != canonical:
                raise ValueError("Conflicting contents for an existing source event.")
            if not earlier:
                prior = self.db.execute("SELECT seq FROM checkpoint").fetchone()[0]
                if (sequence is None and prior is not None) or (sequence is not None and prior is not None and sequence <= int(prior)):
                    raise ValueError("Source change order moved backward.")
                for kind, key, before, after in ops:
                    old = self.db.execute("SELECT cents FROM accounts WHERE id=?",(key,)).fetchone()
                    if kind == "I" and old is None:
                        self.db.execute("INSERT INTO accounts VALUES (?,?)",(key,after))
                    elif kind == "U" and old is not None and (before is None or old[0] == before):
                        self.db.execute("UPDATE accounts SET cents=? WHERE id=?",(after,key))
                    elif kind == "D" and old is not None and (before is None or old[0] == before):
                        self.db.execute("DELETE FROM accounts WHERE id=?",(key,))
                    else:
                        raise ValueError("Source operation or before-image conflicts with the target row.")
                self.db.execute("INSERT INTO receipt VALUES(?,?)",(event,canonical))
                if sequence is not None:
                    self.db.execute("UPDATE checkpoint SET seq=?",(str(sequence),))
            self.db.execute("INSERT INTO delivery VALUES(?,?)",(offset,payload_hash))
            self.db.execute("UPDATE checkpoint SET next_offset=?",(offset+1,))
            self.db.commit()
            return "source-replay" if earlier else "applied"
        except Exception:
            self.db.rollback()
            raise
