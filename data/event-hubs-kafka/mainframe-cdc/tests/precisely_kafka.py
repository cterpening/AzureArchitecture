"""Run the checked-in source transactions through a private Kafka broker and durable receiver."""
from contextlib import closing
import json
from pathlib import Path
import sqlite3
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from broker import broker
from capture import consume
from precisely.message import decoder
from precisely.reconcile import read_source, reconcile
from store import State

SOURCE = ROOT / "precisely"
topic = "precisely-pilot"
layout = json.loads((SOURCE / "layout.example.json").read_text())
parse = decoder(layout)


def native(row):
    return json.dumps({"schema": {"fixture": True}, "payload": {"alias": "PILOT_OUTBOX", "operation": "I", "after_image": row}}).encode()


def script(db, name):
    sql = (SOURCE / name).read_text().replace(" DATA CAPTURE CHANGES", "")
    for statement in sql.split(";"):
        if statement.strip():
            db.execute(statement)


with TemporaryDirectory() as temp, closing(sqlite3.connect(":memory:")) as source, broker(topic) as (publish, new_reader):
    source.execute("ATTACH DATABASE ':memory:' AS ZPILOT")
    source.execute("BEGIN")
    script(source, "source-db2.sql")
    script(source, "source-start.sql")
    units, balances = read_source(source)
    assert balances == {"A": 900, "B": 2100}
    first, transfer = map(native, units)
    publish([first, transfer])
    file = Path(temp)/"receiver.db"
    binding = "native-publisher/PILOTRPL/test-generation"
    state = State(file, binding)
    with closing(new_reader()) as reader:
        assert consume(reader, topic, state, parse, 1)["accounts"] == balances
    state.db.close()

    script(source, "source-interruption.sql")
    units, balances = read_source(source)
    assert [r["UOW_ID"] for r in units] == ["OPEN", "TRANSFER", "NEW", "CLOSE"]
    publish([transfer, native(units[2]), native(units[3])])
    state = State(file, binding)
    with closing(new_reader()) as reader:
        assert consume(reader, topic, state, parse, 4) == {"nextOffset": 5, "accounts": balances}
    assert reconcile(source, file, binding)["committedUnits"] == 4
    assert state.apply(0, first, parse) == "broker-replay"
    original = json.loads(transfer)
    changed = dict(original["payload"]["after_image"], UOW_ID="BAD", SEQ_NO=6)
    changed["CHANGE_BODY"] = '[{"op":"U","id":"A","before":900,"after":800},{"op":"U","id":"B","before":1,"after":2200}]'
    malformed = json.loads(first)
    malformed["payload"]["alias"] = "OTHER"
    for bad in (native(changed), native(dict(changed, UOW_ID="TRANSFER")), json.dumps(malformed).encode()):
        try:
            state.apply(5, bad, parse)
        except ValueError:
            pass
        else:
            raise AssertionError("Accepted wrong alias, conflicting replay, or invalid second leg.")
        assert state.next == 5 and state.accounts() == balances
    source.execute("UPDATE ZPILOT.PRECISE_ACCT SET CENTS=100 WHERE ACCOUNT_ID='B'")
    try:
        reconcile(source, file, binding)
    except ValueError:
        pass
    else:
        raise AssertionError("Independent source/target drift was accepted.")
    state.db.close()
print("Four committed source units, two-leg atomicity, rejected rollback, subscriber restart, source replay and independent balances passed on Kafka.")
