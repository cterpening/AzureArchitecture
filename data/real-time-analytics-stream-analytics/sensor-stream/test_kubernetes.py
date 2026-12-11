"""Drill the AKS workloads on a disposable kind cluster, deleting the processor mid-transaction."""
import argparse
import base64
import json
from pathlib import Path
import secrets
import socket
import subprocess
import time
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4

from deploy import objects


COSMOS_IMAGE = "mcr.microsoft.com/cosmosdb/linux/azure-cosmos-emulator:vnext-latest"
KAFKA_IMAGE = "apache/kafka:4.1.1"
PG_IMAGE = "postgres:17-alpine"


def wait_for(check, seconds=100):
    deadline = time.monotonic() + seconds
    while True:
        if check():
            return
        if time.monotonic() > deadline:
            raise TimeoutError("Timed out waiting for " + str(check))
        time.sleep(.6)


def fixture(name, image, env, port):
    labels = {"app": name}
    pod = {"apiVersion": "v1", "kind": "Pod", "metadata": {"name": name, "labels": labels}, "spec": {
        "containers": [{"name": name, "image": image, "imagePullPolicy": "IfNotPresent",
                        "env": [{"name": k, "value": v} for k, v in env.items()],
                        "readinessProbe": {"tcpSocket": {"port": port}, "periodSeconds": 2}}]}}
    service = {"apiVersion": "v1", "kind": "Service", "metadata": {"name": name}, "spec": {
        "selector": labels, "ports": [{"port": port, "targetPort": port}]}}
    return [pod, service]


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--kubeconfig", required=True, help="Kubeconfig for a disposable kind cluster")
    cli.add_argument("--image", required=True, help="Built sensor image already loaded into this cluster")
    cli.add_argument("--keep", action="store_true", help="Retain this drill's namespace for inspection")
    args = cli.parse_args()
    base = ["kubectl", "--kubeconfig", args.kubeconfig]
    context = subprocess.check_output(base + ["config", "current-context"], text=True).strip()
    if not context.startswith("kind-"):
        raise ValueError("Run this destructive restart drill only on a disposable kind context")
    namespace = "sensor-drill-" + uuid4().hex[:8]
    kubectl = base + ["-n", namespace]

    def kube(*args, body=None):
        return subprocess.run([*kubectl, *args], input=body, capture_output=True, text=True, check=True).stdout.strip()

    def apply(resource):
        kube("apply", "-f", "-", body=json.dumps(resource))

    def sql(query):
        return kube("exec", "pg", "--", "psql", "-X", "-At", "-v", "ON_ERROR_STOP=1", "-U", "sensor", "-d", "sensorstream", "-c", query)

    def probe(port, row):
        req = Request(f"http://127.0.0.1:{port}/readings", data=json.dumps(row).encode(),
                      headers={"Content-Type": "application/json", "Authorization": "Bearer " + token})
        try:
            with urlopen(req, timeout=8) as res:
                return res.status
        except HTTPError as error:
            return error.code

    def source(cmd):
        # The fixture creates data-plane resources normally managed by Terraform or Bicep.
        return kube("exec", "deployment/sensor-ingest", "--", "python", "-c",
                    "from sensor import cosmos; from azure.cosmos import PartitionKey; c=cosmos(); " + cmd)

    token = secrets.token_urlsafe(32)
    password = secrets.token_hex(16)
    postgres = f"host=pg dbname=sensorstream user=sensor password={password}"
    kafka = json.dumps({"bootstrap.servers": "kafka:9092", "security.protocol": "PLAINTEXT"})
    kube("create", "namespace", namespace)
    print("Starting isolated drill", namespace, flush=True)
    forward = lock = None
    try:
        deployment = objects(args.image, namespace, "http://cosmos:8081", local=True)
        rows = fixture("pg", PG_IMAGE, {"POSTGRES_DB": "sensorstream", "POSTGRES_USER": "sensor",
                      "POSTGRES_PASSWORD": password}, 5432)
        rows += fixture("cosmos", COSMOS_IMAGE, {}, 8081)
        rows += fixture("kafka", KAFKA_IMAGE, {
            "KAFKA_NODE_ID": "1", "KAFKA_PROCESS_ROLES": "broker,controller",
            "KAFKA_LISTENERS": "PLAINTEXT://:9092,CONTROLLER://:9093", "KAFKA_ADVERTISED_LISTENERS": "PLAINTEXT://kafka:9092",
            "KAFKA_CONTROLLER_LISTENER_NAMES": "CONTROLLER", "KAFKA_CONTROLLER_QUORUM_VOTERS": "1@localhost:9093",
            "KAFKA_LISTENER_SECURITY_PROTOCOL_MAP": "CONTROLLER:PLAINTEXT,PLAINTEXT:PLAINTEXT",
            "KAFKA_OFFSETS_TOPIC_REPLICATION_FACTOR": "1", "KAFKA_GROUP_INITIAL_REBALANCE_DELAY_MS": "0"}, 9092)
        for name, keys in [("sensor-fixture", {"key": base64.b64encode(b"fixture").decode()}),
                ("sensor-ingress", {"token": token}), ("sensor-relay", {"kafka": kafka}),
                ("sensor-process", {"kafka": kafka, "postgres": postgres}), ("sensor-schema", {"postgres": postgres})]:
            rows.append({"apiVersion": "v1", "kind": "Secret", "metadata": {"name": name}, "stringData": keys})
        apply({"apiVersion": "v1", "kind": "List", "items": rows})
        for pod in ["pg", "kafka", "cosmos"]:
            kube("wait", "--for=condition=Ready", "pod/" + pod, "--timeout=180s")
        kube("exec", "kafka", "--", "/opt/kafka/bin/kafka-topics.sh", "--bootstrap-server", "kafka:9092",
             "--create", "--if-not-exists", "--topic", "sensor-readings", "--partitions", "1", "--replication-factor", "1")
        apply(deployment)
        kube("rollout", "status", "deployment/sensor-ingest", "--timeout=120s")
        source("from azure.cosmos import CosmosClient; import os; "
               "client=CosmosClient(os.environ['COSMOS_ENDPOINT'], os.environ['COSMOS_TEST_KEY'], enable_endpoint_discovery=False); "
               "db=client.create_database_if_not_exists('sensorstream'); db.create_container_if_not_exists('readings',PartitionKey('/sensorId'))")
        kube("wait", "--for=condition=complete", "job/sensor-schema", "--timeout=120s")
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        forward = subprocess.Popen([*kubectl, "port-forward", "svc/sensor-ingest", f"{port}:80"],
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        def ready():
            try:
                with urlopen(f"http://127.0.0.1:{port}/health", timeout=2) as res:
                    return res.status == 200
            except OSError:
                return False

        wait_for(ready)
        def reading(instant, temp):
            return {"id": str(uuid4()), "sensorId": "press-17", "eventAt": f"2026-12-11T12:{instant}Z", "temperature": temp}

        first, second, late = reading("00:58", 21), reading("01:02", 27), reading("00:02", 19)
        assert probe(port, first) == 201 and probe(port, second) == 201
        assert probe(port, first) == 200 and probe(port, dict(first, temperature=88)) == 409
        wait_for(lambda: sql("select count(*) from sensor_readings") == "2")
        assert sql("select next_offset from sensor_offsets") == "2"
        worker = kube("get", "pod", "-l", "app=sensor-process", "-o", "jsonpath={.items[0].metadata.name}")
        lock = subprocess.Popen([*kubectl, "exec", "pg", "--", "env", "PGAPPNAME=proof-lock", "psql", "-U", "sensor",
            "-d", "sensorstream", "-c", "begin; lock table sensor_readings in access exclusive mode; select pg_sleep(120); rollback;"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        wait_for(lambda: sql("select count(*) from pg_stat_activity where application_name='proof-lock' and wait_event='PgSleep'") == "1")
        assert probe(port, late) == 201
        # Recreate loss of the relay's Cosmos acknowledgement after the initial Kafka publish.
        source(f"c.patch_item('{first['id']}', 'press-17', [dict(op='set', path='/forwarded', value=False)])")
        wait_for(lambda: sql("select count(*) from pg_stat_activity where wait_event_type='Lock' and query like 'insert into sensor_readings%'") == "1")
        kube("delete", "pod", worker, "--grace-period=0", "--force", "--wait=false")
        sql("select pg_terminate_backend(pid) from pg_stat_activity where application_name='proof-lock'")
        kube("rollout", "status", "deployment/sensor-process", "--timeout=120s")
        wait_for(lambda: sql("select next_offset from sensor_offsets") == "4", seconds=150)
        assert sql("select count(*) from sensor_readings") == "3"
        assert sql("select count(*) from sensor_conflicts") == "0"
        assert sql("select minute_utc::time,observations,average::int from sensor_minute order by minute_utc") == (
            "12:00:00|2|20\n12:01:00|1|27")
        assert source("print(len(list(c.query_items('SELECT * FROM c',enable_cross_partition_query=True))))") == "3"
        print("Killed processor during a blocked insert. Reconciled 3 Cosmos events, 4 Kafka offsets, 3 PostgreSQL readings and 2 UTC windows.")
    except subprocess.CalledProcessError as exc:
        print(exc.stderr)
        raise
    finally:
        for process in [forward, lock]:
            if process and process.poll() is None:
                process.terminate()
                process.wait(timeout=10)
        if not args.keep:
            kube("delete", "namespace", namespace, "--wait=false")


if __name__ == "__main__":
    main()
