"""Small DL/I fixture for only the calls emitted by the compiled probe."""
import ctypes as c
import os
from pathlib import Path
import sqlite3
import sys

SIZE = {"CUSTOMER": 16, "ORDERS": 8}


def encode(record, segment):
    n = 16 if segment == "CUSTOMER" else 4
    return record[:n].decode("ascii").encode("cp037") + record[n:]


def decode(raw, segment):
    n = 16 if segment == "CUSTOMER" else 4
    return raw[:n].decode("cp037").encode("ascii") + raw[n:]


def run(artifacts):
    runtime = c.CDLL("libcob.so.4", mode=c.RTLD_GLOBAL)
    arglist = (c.c_char_p * 2)(b"IMSPILOT", None)
    runtime.cob_init(1, arglist)
    relay = c.CDLL(str(artifacts / "relay.so"), mode=c.RTLD_GLOBAL)
    program = c.CDLL(str(artifacts / "IMSPILOT.so"))
    db = sqlite3.connect(":memory:")
    db.executescript("CREATE TABLE roots(id BLOB PRIMARY KEY, raw BLOB NOT NULL);"
                     "CREATE TABLE children(parent BLOB, id BLOB, raw BLOB NOT NULL, PRIMARY KEY(parent,id));")
    parent = last = held = None
    errors = []
    def dispatch(op, pcb, buf, first, second):
        nonlocal parent, last, held
        code = c.string_at(op, 4).decode().strip()
        status = b"  "
        def selected(ssa):
            return c.string_at(ssa, 23)[19:23].decode("ascii").encode("cp037")
        try:
            if code == "ISRT":
                if c.string_at(first, 9) == b"CUSTOMER ":
                    raw = encode(c.string_at(buf, 16), "CUSTOMER")
                    db.execute("INSERT INTO roots VALUES(?,?)", (raw[:4], raw))
                else:
                    key = selected(first)
                    assert c.string_at(second, 9) == b"ORDERS   " and db.execute("SELECT 1 FROM roots WHERE id=?", (key,)).fetchone()
                    raw = encode(c.string_at(buf, 8), "ORDERS")
                    db.execute("INSERT INTO children VALUES(?,?,?)", (key,raw[:4],raw))
            elif code == "GU":
                parent, last, held = selected(first), None, None
                row = db.execute("SELECT raw FROM roots WHERE id=?", (parent,)).fetchone()
                if row:
                    c.memmove(buf, decode(row[0], "CUSTOMER"), 16)
                else:
                    parent, status = None, b"GE"
            elif code == "GNP":
                held = None
                assert parent and c.string_at(first, 9) == b"ORDERS   "
                row = db.execute("SELECT id,raw FROM children WHERE parent=? AND id>? ORDER BY id LIMIT 1", (parent,last or b"")).fetchone()
                if row:
                    last = row[0]
                    c.memmove(buf, decode(row[1], "ORDERS"), 8)
                else:
                    status = b"GE"
            elif code == "GHU":
                parent, last = selected(first), selected(second)
                row = db.execute("SELECT raw FROM children WHERE parent=? AND id=?", (parent,last)).fetchone()
                if row:
                    held = (parent,last)
                    c.memmove(buf, decode(row[0], "ORDERS"), 8)
                else:
                    held, status = None, b"GE"
            elif code == "REPL":
                if held:
                    raw = encode(c.string_at(buf, 8), "ORDERS")
                    assert raw[:4] == held[1]
                    db.execute("UPDATE children SET raw=? WHERE parent=? AND id=?", (raw, *held))
                    held = None
                else:
                    status = b"DJ"
            else:
                raise ValueError("Unexpected call: " + code)
        except Exception as exc:
            errors.append(exc)
            status = b"XX"
        c.memmove(pcb + 10, status, 2)
        return 0
    callback = c.CFUNCTYPE(c.c_int, *([c.c_void_p]*5))(dispatch)
    relay.set_dli_handler.argtypes = [type(callback)]
    relay.set_dli_handler(callback)
    pcb = c.create_string_buffer(b" "*96)
    program.IMSPILOT.argtypes = [c.c_void_p]
    program.IMSPILOT(c.byref(pcb))
    if errors:
        raise errors[0]
    rows = list(db.execute("SELECT parent,id,raw FROM children ORDER BY parent,id"))
    assert len(rows) == 3 and rows[1][2][:4] == "0002".encode("cp037")
    assert rows[1][2][4:].hex() == "0000775c" and rows[2][2][4:].hex() == "0009900c"
    assert rows[0][0] != rows[2][0] and rows[0][1] == rows[2][1]


if __name__ == "__main__":
    run(Path(sys.argv[1]))
