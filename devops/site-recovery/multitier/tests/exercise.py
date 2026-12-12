"""Exercise regional cutover and failback with real TDS writes, streaming replication, web proxies and a health-checked router."""

import argparse
from contextlib import ExitStack
import json
from pathlib import Path
import secrets
import subprocess
import tempfile
import time
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen
from uuid import uuid4

import pytds

DB = "jonathanpotts/babelfishpg@sha256:a2c5e6381b2984c251d25ac22171d095e95e5156e45770dd6c0da10384c7712b"
WEB = "nginxinc/nginx-unprivileged:1.29-alpine"
ROUTER = "mirror.gcr.io/library/haproxy:3.2-alpine"
PGBIN = "/opt/babelfish/bin/"
DATA = "/var/lib/babelfish/data"


def docker(*args, data=None):
    cmd = subprocess.run(["docker", *args], input=data, capture_output=True)
    if cmd.returncode:
        raise RuntimeError(
            f"Docker {args[0]} failed: " + cmd.stderr.decode(errors="replace")
        )
    return cmd.stdout.decode().strip()


def container(stack, name, args):
    docker("run", "-d", "--name", name, *args)
    stack.callback(subprocess.run, ["docker", "rm", "-fv", name], capture_output=True)


def port(name, internal):
    return int(docker("port", name, str(internal) + "/tcp").split(":")[-1])


def retry(check, description, seconds=80):
    end = time.monotonic() + seconds
    last = None
    while time.monotonic() < end:
        try:
            if check():
                return
        except (RuntimeError, OSError, pytds.Error) as error:
            last = error
        time.sleep(0.4)
    raise RuntimeError(f"Timed out waiting for {description}: {last}")


def pg(name, sql):
    return docker(
        "exec",
        "-i",
        name,
        PGBIN + "psql",
        "-X",
        "-Atq",
        "-U",
        "postgres",
        "-v",
        "ON_ERROR_STOP=1",
        data=sql.encode(),
    )


def http(port_number, path, payload=None):
    req = Request(
        f"http://127.0.0.1:{port_number}{path}",
        data=json.dumps(payload).encode() if payload else None,
        headers={"Content-Type": "application/json"},
    )
    try:
        with urlopen(req, timeout=15) as response:
            return response.status, json.loads(response.read())
    except HTTPError as err:
        return err.code, {}
    except (URLError, TimeoutError, ConnectionResetError):
        return 0, {}


def run(image):
    prefix = "tier-" + uuid4().hex[:9]
    password = secrets.token_hex(18)
    order = lambda key, cents: {"order_id": key, "receipt": uuid4().hex, "cents": cents}
    seed, first, second = order(1, 500), order(2, 3050), order(3, 2650)
    with tempfile.TemporaryDirectory() as tmp, ExitStack() as stack:
        work = Path(tmp)
        net = prefix + "-net"
        docker("network", "create", net)
        stack.callback(
            subprocess.run, ["docker", "network", "rm", net], capture_output=True
        )
        cidr = json.loads(docker("network", "inspect", net))[0]["IPAM"]["Config"][0][
            "Subnet"
        ]
        east, west = prefix + "-source", prefix + "-replica"
        container(
            stack,
            east,
            [
                "--network",
                net,
                "--network-alias",
                "east-db",
                "-p",
                "127.0.0.1::1433",
                DB,
                "-u",
                "druser",
                "-p",
                password,
            ],
        )
        retry(
            lambda: docker("exec", east, "cat", "/proc/1/comm") == "postgres"
            and pg(east, "SELECT 1") == "1",
            "primary database",
        )
        with pytds.connect(
            "127.0.0.1",
            port=port(east, 1433),
            user="druser",
            password=password,
            database="master",
        ) as conn, conn.cursor() as cur:
            cur.execute(
                "CREATE TABLE dbo.DrOrders(order_id int PRIMARY KEY,receipt varchar(64) NOT NULL,cents int NOT NULL)"
            )
            cur.execute(
                "INSERT INTO dbo.DrOrders VALUES(%s,%s,%s)",
                (seed["order_id"], seed["receipt"], seed["cents"]),
            )
            conn.commit()
        pg(east, f"CREATE ROLE drstream WITH REPLICATION LOGIN PASSWORD '{password}';")
        docker(
            "exec",
            "-i",
            east,
            "sh",
            "-c",
            "cat >> /var/lib/babelfish/data/pg_hba.conf",
            data=f"\nhost replication drstream {cidr} md5\n".encode(),
        )
        pg(east, "SELECT pg_reload_conf()")

        def replica(name, alias, upstream):
            setup = (
                f"{PGBIN}pg_basebackup -h {upstream} -U drstream -D {DATA} -X stream -R --checkpoint=fast && "
                f"chmod 700 {DATA} && exec {PGBIN}postgres -D {DATA}"
            )
            container(
                stack,
                name,
                [
                    "--network",
                    net,
                    "--network-alias",
                    alias,
                    "-e",
                    "PGPASSWORD=" + password,
                    "--entrypoint",
                    "sh",
                    DB,
                    "-ec",
                    setup,
                ],
            )

            def streaming():
                state = docker("inspect", "-f", "{{.State.Status}}", name)
                if state == "exited":
                    logs = subprocess.run(
                        ["docker", "logs", "--tail", "12", name], capture_output=True
                    )
                    raise AssertionError(
                        (logs.stdout + logs.stderr)
                        .decode(errors="replace")
                        .replace(password, "[redacted]")
                    )
                return pg(name, "SELECT pg_is_in_recovery()") == "t"

            retry(streaming, f"{alias} replica")

        def caught_up(name, writer):
            watermark = pg(writer, "SELECT pg_current_wal_flush_lsn()")
            retry(
                lambda: pg(
                    name, f"SELECT pg_last_wal_replay_lsn()>='{watermark}'::pg_lsn"
                )
                == "t",
                "acknowledged database WAL",
            )

        def region(name, mark):
            checkpoint = work / (name + ".json")
            checkpoint.write_text(json.dumps(mark))
            api = prefix + "-api-" + name
            container(
                stack,
                api,
                [
                    "--network",
                    net,
                    "--network-alias",
                    name + "-api",
                    "-e",
                    "SQL_HOST=" + name + "-db",
                    "-e",
                    "SQL_DATABASE=master",
                    "-e",
                    "SQL_USER=druser",
                    "-e",
                    "SQL_PASSWORD=" + password,
                    "-e",
                    "REGION=" + name,
                    "-v",
                    str(work) + ":/evidence:ro",
                    "-e",
                    "WATERMARK_FILE=/evidence/" + name + ".json",
                    image,
                ],
            )
            config = work / (name + ".conf")
            config.write_text(
                "server { listen 8080; resolver 127.0.0.11 valid=1s ipv6=off; location / { set $api http://"
                + name
                + "-api:8080; proxy_pass $api; } }"
            )
            web = prefix + "-web-" + name
            container(
                stack,
                web,
                [
                    "--network",
                    net,
                    "--network-alias",
                    name + "-web",
                    "-p",
                    "127.0.0.1::8080",
                    "-v",
                    str(config) + ":/etc/nginx/conf.d/default.conf:ro",
                    WEB,
                ],
            )
            return checkpoint, port(web, 8080)

        replica(west, "west-db", "east-db")
        caught_up(west, east)
        pg(west, "SELECT pg_wal_replay_pause()")
        ep, ew = region("east", seed)
        wp, ww = region("west", seed)
        cfg = work / "proxy.cfg"
        cfg.write_text("""defaults
  mode http
  timeout connect 2s
  timeout client 15s
  timeout server 15s
  timeout check 10s
frontend client
  bind :8080
  default_backend regional
backend regional
  option httpchk GET /ready
  http-check expect status 200
  server east east-web:8080 check inter 3s fall 1 rise 1
  server west west-web:8080 check inter 3s fall 1 rise 1 backup
""")
        router = prefix + "-router"
        container(
            stack,
            router,
            [
                "--network",
                net,
                "-p",
                "127.0.0.1::8080",
                "-v",
                str(cfg) + ":/usr/local/etc/haproxy/haproxy.cfg:ro",
                ROUTER,
            ],
        )

        def show_failure(exc_type, exc, tb):
            if exc_type is not None:
                for label in [
                    router,
                    prefix + "-web-east",
                    prefix + "-api-east",
                    prefix + "-api-west",
                ]:
                    output = subprocess.run(
                        ["docker", "logs", "--tail", "8", label], capture_output=True
                    )
                    print(
                        label,
                        (output.stdout + output.stderr)
                        .decode(errors="replace")
                        .replace(password, "[redacted]"),
                        flush=True,
                    )

        stack.push(show_failure)
        public = port(router, 8080)
        retry(
            lambda: http(public, "/ready")[1].get("region") == "east",
            "east web/API/SQL",
        )
        submitted = http(public, "/orders", first)
        if submitted[0] != 201:
            logs = subprocess.run(
                ["docker", "logs", "--tail", "15", prefix + "-api-east"],
                capture_output=True,
            )
            raise AssertionError(
                (
                    submitted,
                    (logs.stdout + logs.stderr)
                    .decode(errors="replace")
                    .replace(password, "[redacted]"),
                )
            )
        wp.write_text(json.dumps(first))
        retry(lambda: http(ww, "/ready")[0] == 503, "closed west readiness")
        assert http(ww, "/orders", second)[0] == 503
        assert http(public, "/orders/2")[1]["receipt"] == first["receipt"]
        pg(west, "SELECT pg_wal_replay_resume()")
        caught_up(west, east)
        assert http(ww, "/ready")[0] == 503
        docker("stop", east)
        pg(west, "SELECT pg_promote(true,30)")
        retry(lambda: http(public, "/ready")[1].get("region") == "west", "west cutover")
        assert http(public, "/orders/2")[1]["receipt"] == first["receipt"]
        assert http(public, "/orders", second)[0] == 201
        assert http(public, "/orders/3")[1]["cents"] == 2650
        ep.write_text(json.dumps(second))
        recovered = prefix + "-return"
        replica(recovered, "east-db", "west-db")
        caught_up(recovered, west)
        assert http(ew, "/ready")[0] == 503
        docker("stop", west)
        pg(recovered, "SELECT pg_promote(true,30)")
        retry(
            lambda: http(public, "/ready")[1].get("region") == "east",
            "planned failback",
        )
        for item in (seed, first, second):
            assert (
                http(public, f"/orders/{item['order_id']}")[1]["receipt"]
                == item["receipt"]
            )
        print(
            "Database-first cutover and failback preserved 3 order receipts and 6200 cents. Stale and read-only targets refused service."
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app-image", default="ordered-dr-api:local")
    run(parser.parse_args().app_image)
