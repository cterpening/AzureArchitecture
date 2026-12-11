"""Test the retail topology contract and run AMQP delivery/replay into Microsoft's Kusto emulator."""
import argparse
from copy import deepcopy
import json
from pathlib import Path
import socket
import subprocess
import tempfile
import time
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4

from azure.servicebus import ServiceBusClient
import requests

from inventory import COLUMNS, SUBSCRIPTION, TABLE, TOPIC, schema, send, validate_route


def free_port():
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def create_entity(port, namespace, entity, description):
    body = (f'<entry xmlns="http://www.w3.org/2005/Atom"><content type="application/xml">'
            f'<{description} xmlns="http://schemas.microsoft.com/netservices/2010/10/servicebus/connect"/>'
            '</content></entry>').encode()
    headers = {"Authorization": f"SharedAccessSignature sr=localhost&sig=x&se=1&skn={namespace}",
               "Content-Type": "application/atom+xml;type=entry;charset=utf-8"}
    req = Request(f"http://127.0.0.1:{port}/{entity}?api-version=2021-05", data=body, headers=headers, method="PUT")
    for attempt in range(80):
        try:
            with urlopen(req, timeout=2) as response:
                assert response.status in (200, 201)
            return
        except HTTPError as exc:
            raise RuntimeError(exc.read().decode()) from exc
        except OSError:
            if attempt == 79:
                raise
            time.sleep(.25)


def test_route():
    workspace, house, connection = [str(uuid4()) for _ in range(3)]
    source = {"name": "source", "type": "AzureServiceBus", "status": "Running", "properties": {
        "serviceBusType": "Topic", "dataConnectionId": connection, "topicOrQueueName": TOPIC,
        "subscriptionName": SUBSCRIPTION}}
    stream = {"name": "stream", "type": "DefaultStream", "inputNodes": [{"name": "source"}]}
    sink = {"name": "sink", "type": "Eventhouse", "status": "Running", "inputNodes": [{"name": "stream"}],
            "properties": {"dataIngestionMode": "ProcessedIngestion", "workspaceId": workspace, "itemId": house,
                           "databaseName": "Retail", "tableName": TABLE, "inputSerialization": {"type": "Json"}}}
    topology = {"sources": [source], "streams": [stream], "destinations": [sink]}
    assert validate_route(topology, workspace, house, "Retail", connection) == "sink"
    for key, field, value in [("destinations", "inputNodes", [{"name": "another-stream"}]),
                              ("streams", "inputNodes", [{"name": "another-source"}]),
                              ("sources", "status", "Failed"), ("destinations", "status", "Failed")]:
        broken = deepcopy(topology)
        broken[key][0][field] = value
        try:
            validate_route(broken, workspace, house, "Retail", connection)
        except ValueError:
            continue
        raise AssertionError(f"Accepted invalid {key}/{field}")


def drill(client, kusto_port):
    database = "Retail" + uuid4().hex

    def kusto(command, management=False, db=database):
        route = "mgmt" if management else "query"
        response = requests.post(f"http://127.0.0.1:{kusto_port}/v1/rest/{route}",
                                 json={"db": db, "csl": command}, timeout=90)
        if not response.ok:
            raise AssertionError(response.text)
        return response.json()["Tables"][0]["Rows"]

    kusto(f'.create database {database} persist (@"/kustodata/dbs/{database}/md", @"/kustodata/dbs/{database}/data")',
          management=True, db="")
    for command in schema():
        kusto(command, management=True)
    when = "2026-12-11T16:00:00Z"
    movement = {"EventId": str(uuid4()), "StoreId": "store-22", "Sku": "shirt", "Delta": 7, "OccurredAt": when}
    sale = dict(movement, EventId=str(uuid4()), Delta=-2)
    conflict = dict(movement, EventId=str(uuid4()), Delta=4)
    events = [movement, movement, sale, conflict, dict(conflict, Delta=5)]
    with client.get_topic_sender(TOPIC) as sender:
        for event in events:
            send(sender, event)

    abandoned = None
    with client.get_subscription_receiver(TOPIC, SUBSCRIPTION, prefetch_count=0, max_wait_time=3) as receiver:
        # Stand in for Fabric's connector. Persist each delivery before settlement.
        for _ in range(len(events) + 1):
            messages = receiver.receive_messages(max_message_count=1, max_wait_time=5)
            assert len(messages) == 1
            message = messages[0]
            row = json.loads(str(message))
            assert str(message.message_id) == row["EventId"] and str(message.content_type) == "application/json"
            fields = [json.dumps(row[k]) for k in ["EventId", "StoreId", "Sku", "Delta"]]
            fields.append("datetime(" + row["OccurredAt"] + ")")
            kusto(f".set-or-append {TABLE} <| datatable({COLUMNS})[" + ", ".join(fields) + "]", management=True)
            if abandoned is None:
                abandoned = message.sequence_number
                receiver.abandon_message(message)
            else:
                if message.sequence_number == abandoned:
                    assert message.delivery_count >= 1
                receiver.complete_message(message)
        assert not receiver.receive_messages(max_message_count=1, max_wait_time=1)
    assert kusto(f"{TABLE} | count") == [[6]]
    assert kusto(f'{TABLE} | where EventId == "{movement["EventId"]}" | count') == [[3]]
    assert kusto(f'RetailEffective() | where EventId == "{conflict["EventId"]}" | count') == [[0]]
    assert kusto("RetailEffective() | summarize Moves=count(), NetUnits=sum(Delta) by StoreId, Sku") == [
        ["store-22", "shirt", 2, 5]]
    print("Six raw deliveries, including one abandon/redelivery and one conflicting ID. Two effective movements, net +5.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kusto-port", required=True, type=int, help="Loopback port for a disposable Kusto emulator")
    parser.add_argument("--emulator", nargs="+", default=["almost-servicebus"])
    args = parser.parse_args()
    test_route()
    port = free_port()
    namespace = "retail" + uuid4().hex
    with tempfile.TemporaryDirectory() as directory:
        log_path = Path(directory) / "broker.log"
        with log_path.open("w+", encoding="utf-8", errors="replace") as log:
            process = subprocess.Popen([*args.emulator, "--Port", str(port), "--AdminPort", str(free_port()),
                                        "--DashboardPort", "0"], cwd=directory, stdout=log, stderr=subprocess.STDOUT)
            try:
                create_entity(port, namespace, TOPIC, "TopicDescription")
                create_entity(port, namespace, f"{TOPIC}/subscriptions/{SUBSCRIPTION}", "SubscriptionDescription")
                connection = (f"Endpoint=sb://127.0.0.1:{port};SharedAccessKeyName={namespace};"
                              "SharedAccessKey=emulator;UseDevelopmentEmulator=true")
                with ServiceBusClient.from_connection_string(connection, retry_total=0) as client:
                    drill(client, args.kusto_port)
            except Exception:
                log.flush()
                log.seek(0)
                print(log.read()[-1800:])
                raise
            finally:
                process.terminate()
                process.wait(timeout=15)


if __name__ == "__main__":
    main()
