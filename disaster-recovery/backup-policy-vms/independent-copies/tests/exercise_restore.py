"""Run two independent archive captures, test real S3 Object Lock, then recover into an isolated PostgreSQL instance."""

import argparse
from contextlib import ExitStack
from datetime import datetime, timezone
import hashlib
import json
import secrets
import subprocess
import time
from uuid import uuid4

import boto3
from botocore.config import Config
from botocore.exceptions import (
    ClientError,
    EndpointConnectionError,
    ConnectionClosedError,
)


def docker(*args, data=None):
    result = subprocess.run(["docker", *args], input=data, capture_output=True)
    if result.returncode:
        raise RuntimeError(
            f"Docker {args[0]} failed: {result.stderr.decode(errors='replace')}"
        )
    return result.stdout


def container(stack, name, *args):
    docker("run", "--detach", "--name", name, *args)
    stack.callback(subprocess.run, ["docker", "rm", "-fv", name], capture_output=True)


def network(stack, name):
    docker("network", "create", "--internal", name)
    stack.callback(
        subprocess.run, ["docker", "network", "rm", name], capture_output=True
    )
    return name


def pg_ready(name):
    for _ in range(80):
        if (
            subprocess.run(
                ["docker", "exec", name, "pg_isready", "-U", "postgres"],
                capture_output=True,
            ).returncode
            == 0
        ):
            return
        time.sleep(0.4)
    raise RuntimeError(f"{name} did not become ready")


def psql(name, statement):
    return docker(
        "exec",
        "-i",
        name,
        "psql",
        "-U",
        "postgres",
        "-v",
        "ON_ERROR_STOP=1",
        "-At",
        data=statement.encode(),
    )


def endpoint(name, user, password):
    port = docker("port", name, "9000/tcp").decode().strip().split(":")[-1]
    return boto3.client(
        "s3",
        endpoint_url=f"http://127.0.0.1:{port}",
        region_name="us-east-1",
        aws_access_key_id=user,
        aws_secret_access_key=password,
        config=Config(s3={"addressing_style": "path"}, retries={"max_attempts": 1}),
    )


BUCKET = "regional-recovery"
KEY = "receipts/database.dump"
ROWS = "COPY (SELECT id, cents FROM ledger ORDER BY id) TO STDOUT WITH CSV;"
SEED = b"1,2150\n2,475\n3,8200\n4,175\n"


def prepare_store(client):
    for _ in range(80):
        try:
            client.create_bucket(Bucket=BUCKET, ObjectLockEnabledForBucket=True)
            break
        except (EndpointConnectionError, ConnectionClosedError, ClientError) as error:
            if (
                isinstance(error, ClientError)
                and error.response["ResponseMetadata"]["HTTPStatusCode"] < 500
            ):
                raise
            time.sleep(0.5)
    else:
        raise RuntimeError("Object store did not become ready")
    client.put_object_lock_configuration(
        Bucket=BUCKET,
        ObjectLockConfiguration={
            "ObjectLockEnabled": "Enabled",
            "Rule": {"DefaultRetention": {"Mode": "COMPLIANCE", "Days": 30}},
        },
    )


def publish(stage, client):
    directory = (
        docker("exec", stage, "python3", "/opt/recovery/capture.py", "/tmp")
        .decode()
        .strip()
    )
    receipt = json.loads(docker("exec", stage, "cat", directory + "/receipt.json"))
    archive = docker("exec", stage, "cat", directory + "/database.dump")
    assert (
        hashlib.sha256(archive).hexdigest() == receipt["sha256"]
        and len(archive) == receipt["bytes"]
    )
    response = client.put_object(
        Bucket=BUCKET, Key=KEY, Body=archive, ChecksumAlgorithm="SHA256"
    )
    version = response["VersionId"]
    lock = client.get_object_retention(Bucket=BUCKET, Key=KEY, VersionId=version)[
        "Retention"
    ]
    assert (
        lock["Mode"] == "COMPLIANCE"
        and (lock["RetainUntilDate"] - datetime.now(timezone.utc)).days >= 29
    )
    return {**receipt, "version": version}


def expect_denied(operation, codes):
    try:
        operation()
    except ClientError as error:
        assert error.response["Error"]["Code"] in codes, error.response
    else:
        raise AssertionError("The protected operation succeeded")


def restore(stack, name, image, client, receipt, approved_hash):
    archive = client.get_object(Bucket=BUCKET, Key=KEY, VersionId=receipt["version"])[
        "Body"
    ].read()
    assert hashlib.sha256(archive).hexdigest() == receipt["sha256"]
    container(
        stack,
        name,
        "--network",
        "none",
        "-e",
        "POSTGRES_PASSWORD=" + secrets.token_hex(20),
        image,
    )
    pg_ready(name)
    docker(
        "exec",
        "-i",
        name,
        "pg_restore",
        "--exit-on-error",
        "--single-transaction",
        "--no-owner",
        "--no-privileges",
        "-U",
        "postgres",
        "-d",
        "postgres",
        data=archive,
    )
    rows = psql(name, ROWS)
    assert hashlib.sha256(rows).hexdigest() == approved_hash
    assert psql(name, "SELECT count(*),sum(cents) FROM ledger;").strip() == b"4|11000"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--postgres-image", default="backup-drill-pg:local")
    parser.add_argument(
        "--store-image",
        default="rustfs/rustfs@sha256:69bd3c4d8d79b74723bfd68c9fbd9085155d4d4b44a5a136d87502f3075cc68c",
    )
    args = parser.parse_args()
    prefix = "backup-" + uuid4().hex[:10]
    with ExitStack() as stack:
        names = [prefix + "-primary", prefix + "-secondary"]
        networks = [network(stack, n + "-net") for n in names]
        source = prefix + "-ledger"
        container(
            stack,
            source,
            "--network",
            networks[0],
            "--network-alias",
            "ledger",
            "-e",
            "POSTGRES_PASSWORD=" + secrets.token_hex(22),
            args.postgres_image,
        )
        docker("network", "connect", "--alias", "ledger", networks[1], source)
        pg_ready(source)
        psql(
            source,
            "CREATE TABLE ledger(id integer PRIMARY KEY,cents integer NOT NULL); INSERT INTO ledger VALUES (4,175),(1,2150),(2,475),(3,8200);",
        )
        assert psql(source, ROWS) == SEED
        approved_hash = hashlib.sha256(SEED).hexdigest()
        clients, stages, credentials = [], [], []
        for i, name in enumerate(names):
            user, password = "reader" + str(i), secrets.token_hex(24)
            psql(
                source,
                f"CREATE ROLE {user} LOGIN PASSWORD '{password}'; GRANT SELECT ON ledger TO {user};",
            )
            stage = name + "-stage"
            container(
                stack,
                stage,
                "--network",
                networks[i],
                "-e",
                "PGHOST=ledger",
                "-e",
                "PGDATABASE=postgres",
                "-e",
                "PGUSER=" + user,
                "-e",
                "PGPASSWORD=" + password,
                args.postgres_image,
                "sleep",
                "infinity",
            )
            stages.append(stage)
            identity, key = "archive" + str(i), secrets.token_hex(24)
            container(
                stack,
                name,
                "--publish",
                "127.0.0.1::9000",
                "-e",
                "RUSTFS_ACCESS_KEY=" + identity,
                "-e",
                "RUSTFS_SECRET_KEY=" + key,
                args.store_image,
            )
            client = endpoint(name, identity, key)
            prepare_store(client)
            clients.append(client)
            credentials.append((identity, key))
        expected = [publish(stage, client) for stage, client in zip(stages, clients)]
        cutoff = datetime.now(timezone.utc)
        psql(source, "UPDATE ledger SET cents=100 WHERE id=3;")
        later = [publish(stage, client) for stage, client in zip(stages, clients)]
        for client, before, after in zip(clients, expected, later):
            assert (
                datetime.fromisoformat(before["completedUtc"])
                <= cutoff
                <= datetime.fromisoformat(after["startedUtc"])
            )
            assert (
                before["version"] != after["version"]
                and before["sha256"] != after["sha256"]
            )
            expect_denied(
                lambda: client.delete_object(
                    Bucket=BUCKET, Key=KEY, VersionId=before["version"]
                ),
                {"AccessDenied", "InvalidRequest", "MethodNotAllowed"},
            )
        wrong_identity = endpoint(names[1], *credentials[0])
        expect_denied(
            lambda: wrong_identity.get_object(Bucket=BUCKET, Key=KEY),
            {"AccessDenied", "InvalidAccessKeyId", "SignatureDoesNotMatch"},
        )
        docker("stop", source)
        for i, name in enumerate(names):
            receipts = [
                r
                for r in (later[i], expected[i])
                if datetime.fromisoformat(r["completedUtc"]) <= cutoff
            ]
            selected = max(receipts, key=lambda r: r["completedUtc"])
            restore(
                stack,
                name + "-clean",
                args.postgres_image,
                clients[i],
                selected,
                approved_hash,
            )
            docker("stop", name)
        print(
            f"Two version-specific deletes and cross-store credentials were rejected. Both isolated restores recovered 4 rows, 11000 cents and SHA-256 {approved_hash}."
        )


if __name__ == "__main__":
    main()
