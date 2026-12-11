"""Record physical-standby observations and reconcile a synthetic application receipt."""

import argparse
from datetime import datetime, timedelta, timezone
import hashlib
import json
import os
from pathlib import Path
import re
from uuid import UUID
from zoneinfo import ZoneInfo

import oracledb

LAG = re.compile(r"\+(\d+) (\d{2}):(\d{2}):(\d{2})(?:\.(\d+))?\Z")
METRICS = {"transport lag", "apply lag"}


def seconds(value):
    match = LAG.fullmatch(value or "")
    if not match:
        raise ValueError("No valid nonnegative Data Guard interval.")
    days, hours, minutes, sec, fraction = match.groups()
    if int(hours) >= 24 or int(minutes) >= 60 or int(sec) >= 60:
        raise ValueError("Invalid Data Guard interval.")
    return timedelta(
        days=int(days), hours=int(hours), minutes=int(minutes), seconds=int(sec)
    ).total_seconds() + float("0." + (fraction or "0"))


def db_time(value, zone):
    # Oracle exposes these two columns as local date/time strings.
    parsed = datetime.strptime(value, "%m/%d/%Y %H:%M:%S").replace(tzinfo=zone)
    if parsed.utcoffset() != parsed.replace(fold=1).utcoffset():
        raise ValueError(
            "Ambiguous database local time. Collect another observation outside the clock change."
        )
    return parsed.astimezone(timezone.utc).isoformat()


def observe(connection, source, zone):
    with connection.cursor() as cursor:
        name, role, mode = cursor.execute(
            "select db_unique_name, database_role, open_mode from v$database"
        ).fetchone()
        if role != "PHYSICAL STANDBY":
            raise ValueError("Connect to the physical standby for a lag observation.")
        rows = cursor.execute(
            """
            select name, value, datum_time, time_computed from v$dataguard_stats
            where name in ('transport lag','apply lag') and upper(source_db_unique_name) = upper(:source)
        """,
            source=source,
        ).fetchall()
    if len(rows) != 2 or {r[0] for r in rows} != METRICS:
        raise ValueError(
            "The expected source must report one transport and one apply metric."
        )
    metrics = {
        key: dict(
            seconds=seconds(value),
            datum=db_time(datum, zone),
            computed=db_time(computed, zone),
        )
        for key, value, datum, computed in rows
    }
    return dict(
        standby=name,
        source=source,
        role=role,
        mode=mode,
        observed=datetime.now(timezone.utc).isoformat(),
        metrics=metrics,
    )


def instant(value):
    result = datetime.fromisoformat(value)
    if result.utcoffset() is None:
        raise ValueError("Require absolute timestamps with time zones.")
    return result


def check_observations(
    first, second, *, source, standby, max_age, max_transport, max_apply
):
    limits = {"transport lag": max_transport, "apply lag": max_apply}
    if (
        min(max_age, max_transport, max_apply) < 0
        or source.casefold() == standby.casefold()
    ):
        raise ValueError("Use distinct databases and nonnegative thresholds.")
    if instant(second["observed"]) <= instant(first["observed"]):
        raise ValueError("Collect two distinct, ordered observations.")
    for sample in (first, second):
        if (
            sample["role"] != "PHYSICAL STANDBY"
            or sample["standby"].casefold() != standby.casefold()
            or sample["source"].casefold() != source.casefold()
            or set(sample["metrics"]) != METRICS
        ):
            raise ValueError("Unexpected database identity, role or metrics.")
        observed = instant(sample["observed"])
        for key, limit in limits.items():
            row = sample["metrics"][key]
            datum, computed = instant(row["datum"]), instant(row["computed"])
            if (
                not datum <= computed <= observed
                or not 0 <= (observed - datum).total_seconds() <= max_age
                or not 0 <= row["seconds"] <= limit
            ):
                raise ValueError(f"Stale, inconsistent or excessive {key}.")
    for key in METRICS:
        if instant(second["metrics"][key]["datum"]) <= instant(
            first["metrics"][key]["datum"]
        ):
            raise ValueError(f"The source datum for {key} did not advance.")
    return {
        "source": source,
        "standby": standby,
        "observations": 2,
        "transport_seconds": second["metrics"]["transport lag"]["seconds"],
        "apply_seconds": second["metrics"]["apply lag"]["seconds"],
    }


def receipt(connection, receipt_id, amounts, write=False):
    receipt_id = str(UUID(receipt_id))
    if not 1 <= len(amounts) <= 1000 or any(
        type(x) is not int or abs(x) > 999999999999 for x in amounts
    ):
        raise ValueError(
            "Supply 1–1000 integer cent amounts in the fixture schema's range."
        )
    with connection.cursor() as cursor:
        if write:
            try:
                cursor.execute(
                    "insert into migration_proof_receipt(receipt_id) values (:id)",
                    id=receipt_id,
                )
                cursor.executemany(
                    "insert into migration_proof_line(receipt_id,line_no,amount_cents) values (:1,:2,:3)",
                    [(receipt_id, n, value) for n, value in enumerate(amounts, 1)],
                )
                connection.commit()
            except oracledb.IntegrityError as exc:
                connection.rollback()
                if exc.args[0].code != 1:
                    raise
            except oracledb.Error:
                connection.rollback()
                raise
        actual = cursor.execute(
            """
            select l.line_no,l.amount_cents from migration_proof_receipt r
            join migration_proof_line l on l.receipt_id=r.receipt_id
            where r.receipt_id=:id order by l.line_no
        """,
            id=receipt_id,
        ).fetchall()
    if actual != list(enumerate(amounts, 1)):
        raise ValueError("The committed receipt and detail rows do not match.")
    value = dict(receipt=receipt_id, lines=amounts, total_cents=sum(amounts))
    value["sha256"] = hashlib.sha256(
        json.dumps(value, sort_keys=True, separators=(",", ":")).encode()
    ).hexdigest()
    return value


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    obs = sub.add_parser("observe")
    obs.add_argument("--source", required=True)
    obs.add_argument("--database-zone", required=True)
    check = sub.add_parser("check")
    check.add_argument("first", type=Path)
    check.add_argument("second", type=Path)
    for key in ("source", "standby"):
        check.add_argument("--" + key, required=True)
    for key in ("max-age", "max-transport", "max-apply"):
        check.add_argument("--" + key, required=True, type=int)
    for action in ("put", "read"):
        command = sub.add_parser(action)
        command.add_argument("--id", required=True)
        command.add_argument("--line", required=True, action="append", type=int)
    args = parser.parse_args()
    if args.action == "check":
        result = check_observations(
            json.loads(args.first.read_text(encoding="utf-8-sig")),
            json.loads(args.second.read_text(encoding="utf-8-sig")),
            source=args.source,
            standby=args.standby,
            max_age=args.max_age,
            max_transport=args.max_transport,
            max_apply=args.max_apply,
        )
    else:
        with oracledb.connect(
            user=os.environ["ORACLE_PROOF_USER"],
            password=os.environ["ORACLE_PROOF_PASSWORD"],
            dsn=os.environ["ORACLE_PROOF_DSN"],
        ) as connection:
            result = (
                observe(connection, args.source, ZoneInfo(args.database_zone))
                if args.action == "observe"
                else receipt(connection, args.id, args.line, args.action == "put")
            )
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
