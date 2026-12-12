"""Check synchronous commit, read-only standby, isolation and recovery with real PostgreSQL processes."""

import argparse
import contextlib
import secrets
import subprocess
import time
from uuid import uuid4


def docker(*args, check=True):
    result = subprocess.run(
        ["docker", *args], capture_output=True, text=True, timeout=90
    )
    if check and result.returncode:
        raise RuntimeError(f"Docker {args[:2]} failed: {result.stderr}")
    return result


def eventually(call, expected):
    for _ in range(90):
        value = call()
        if value == expected:
            return
        time.sleep(0.35)
    raise RuntimeError(f"Expected {expected!r}, last result was {value!r}")


def exercise(image):
    name = "sap-hsr-" + uuid4().hex[:8]
    secret = secrets.token_hex(24)
    marker = secrets.token_hex(24)
    primary = name + "-primary"
    standby = name + "-secondary"

    def sql(node, query, check=True):
        return docker(
            "exec",
            node,
            "psql",
            "-U",
            "postgres",
            "-qAt",
            "-v",
            "ON_ERROR_STOP=1",
            "-c",
            query,
            check=check,
        )

    with contextlib.ExitStack() as stack:
        docker("network", "create", "--internal", name)
        stack.callback(docker, "network", "rm", name, check=False)
        for node in (primary, standby):
            docker("volume", "create", node)
            stack.callback(docker, "volume", "rm", node, check=False)
        docker(
            "run",
            "-d",
            "--name",
            primary,
            "--network",
            name,
            "--network-alias",
            "primary",
            "-e",
            "POSTGRES_PASSWORD=" + secret,
            "-v",
            primary + ":/var/lib/postgresql/data",
            image,
        )
        stack.callback(docker, "rm", "-f", primary, check=False)
        eventually(lambda: sql(primary, "select 1", False).stdout.strip(), "1")
        sql(
            primary,
            "CREATE ROLE hsr_secondary WITH REPLICATION LOGIN PASSWORD '"
            + secret
            + "'",
        )
        docker(
            "exec",
            primary,
            "sh",
            "-ec",
            "echo 'host replication hsr_secondary all scram-sha-256' >> \"$PGDATA/pg_hba.conf\"",
        )
        sql(primary, "select pg_reload_conf()")
        docker(
            "run",
            "-d",
            "--name",
            standby,
            "--network",
            name,
            "-e",
            "PGPASSWORD=" + secret,
            "-v",
            standby + ":/var/lib/postgresql/data",
            image,
            "sh",
            "-ec",
            'chown postgres:postgres "$PGDATA"; chmod 700 "$PGDATA"; gosu postgres pg_basebackup -d "host=primary user=hsr_secondary application_name=hsr_secondary" -D "$PGDATA" -R -X stream --checkpoint=fast; exec docker-entrypoint.sh postgres',
        )
        stack.callback(docker, "rm", "-f", standby, check=False)
        eventually(
            lambda: sql(standby, "select pg_is_in_recovery()", False).stdout.strip(),
            "t",
        )
        sql(
            primary,
            "ALTER SYSTEM SET synchronous_standby_names='FIRST 1 (hsr_secondary)'",
        )
        sql(primary, "SELECT pg_reload_conf()")
        eventually(
            lambda: sql(
                primary,
                "select sync_state from pg_stat_replication where application_name='hsr_secondary'",
            ).stdout.strip(),
            "sync",
        )
        sql(
            primary,
            "SET synchronous_commit='remote_apply'; CREATE TABLE receipts(id text primary key); INSERT INTO receipts VALUES ('"
            + marker
            + "')",
        )
        assert sql(standby, "select id from receipts").stdout.strip() == marker
        assert (
            sql(standby, "insert into receipts values ('premature')", False).returncode
            != 0
        )
        docker("kill", primary)
        assert (
            docker("inspect", "--format", "{{.State.Running}}", primary).stdout.strip()
            == "false"
        )
        assert sql(standby, "select pg_promote(true,30)").stdout.strip() == "t"
        sql(standby, "insert into receipts values ('recovered')")
        assert set(
            sql(standby, "select id from receipts").stdout.strip().splitlines()
        ) == {marker, "recovered"}
        print(
            "Real synchronous remote-apply commit reached the read-only standby, premature writes were denied, and the isolated primary's last record survived promotion and a new write."
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--image", default="postgres:17-alpine")
    exercise(parser.parse_args().image)
