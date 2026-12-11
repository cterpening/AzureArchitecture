"""Install inventory KQL objects and prove a native Service Bus → Eventstream → Eventhouse path."""
import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import time
from uuid import UUID, uuid4

import requests
from azure.identity import DefaultAzureCredential
from azure.kusto.data import KustoClient, KustoConnectionStringBuilder
from azure.servicebus import ServiceBusClient, ServiceBusMessage


TOPIC = "retail-events"
SUBSCRIPTION = "fabric-inventory"
TABLE = "RetailInventoryRaw"
COLUMNS = "EventId:string, StoreId:string, Sku:string, Delta:long, OccurredAt:datetime"


def schema():
    effective = Path(__file__).with_name("effective.kql").read_text()
    return [f".create-merge table {TABLE} ({COLUMNS})",
            ".create-or-alter function RetailEffective() {\n" + effective + "\n}"]


def validate_route(topology, workspace, eventhouse, database, connection):
    expected = {"dataConnectionId": connection, "serviceBusType": "Topic",
                "topicOrQueueName": TOPIC, "subscriptionName": SUBSCRIPTION}
    sources = {x["name"] for x in topology.get("sources", [])
               if x["type"] == "AzureServiceBus" and x.get("status") == "Running"
               and expected.items() <= x["properties"].items()}
    # The supported setup maps the input columns directly through the default stream.
    streams = {x["name"] for x in topology.get("streams", []) if x["type"] == "DefaultStream"
               and any(i["name"] in sources for i in x.get("inputNodes", []))}
    sink = {"workspaceId": workspace, "itemId": eventhouse, "databaseName": database,
            "tableName": TABLE, "dataIngestionMode": "ProcessedIngestion"}
    for x in topology.get("destinations", []):
        if (x["type"] == "Eventhouse" and x.get("status") == "Running"
                and sink.items() <= x["properties"].items()
                and any(i["name"] in streams for i in x.get("inputNodes", []))):
            return x["name"]
    raise ValueError("The running Service Bus topic, default stream and expected Eventhouse table must be connected")


def send(sender, movement):
    payload = json.dumps(movement, separators=(",", ":"))
    sender.send_messages(ServiceBusMessage(payload, message_id=movement["EventId"],
                                          content_type="application/json", subject="inventory.moved"))


def probe(args, credential, execute_query):
    token = credential.get_token("https://api.fabric.microsoft.com/.default").token
    url = f"https://api.fabric.microsoft.com/v1/workspaces/{args.workspace}/eventstreams/{args.eventstream}/topology"
    result = requests.get(url, headers={"Authorization": "Bearer " + token}, timeout=30)
    result.raise_for_status()
    destination = validate_route(result.json(), args.workspace, args.eventhouse, args.database, args.connection)
    event_id = str(uuid4())
    movement = {"EventId": event_id, "StoreId": "replay-drill", "Sku": "probe-" + event_id, "Delta": 7,
                "OccurredAt": datetime.now(timezone.utc).isoformat()}
    with ServiceBusClient(args.namespace, credential) as client, client.get_topic_sender(TOPIC) as sender:
        send(sender, movement)
        send(sender, movement)
    predicate = f'| where EventId == "{event_id}"'
    deadline = time.monotonic() + args.timeout
    while True:
        raw = execute_query(f"{TABLE} {predicate} | count")[0][0]
        effective = execute_query(f"RetailEffective() {predicate} | summarize Moves=count(), Units=sum(Delta)")[0]
        if raw >= 2 and (effective[0], effective[1]) == (1, 7):
            print(json.dumps({"destination": destination, "eventId": event_id, "rawRows": raw,
                              "effectiveMoves": effective[0], "units": effective[1]}))
            return
        if time.monotonic() >= deadline:
            raise TimeoutError(f"{event_id}: raw rows {raw}, effective count {effective[0]}, units {effective[1]}")
        time.sleep(5)


def guid(value):
    return str(UUID(value))


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--cluster", required=True, help="Eventhouse HTTPS query URI")
    cli.add_argument("--database", required=True)
    commands = cli.add_subparsers(dest="action", required=True)
    commands.add_parser("schema", help="Create the raw table and install the replay-safe serving function")
    proof = commands.add_parser("prove", help="Send two identical movements and verify both raw and served rows")
    proof.add_argument("--namespace", required=True, help="Service Bus fully qualified namespace")
    for name in ["workspace", "eventstream", "eventhouse", "connection"]:
        proof.add_argument("--" + name, required=True, type=guid)
    proof.add_argument("--timeout", type=int, default=300)
    args = cli.parse_args()
    with DefaultAzureCredential() as credential:
        kcsb = KustoConnectionStringBuilder.with_azure_token_credential(args.cluster, credential)
        with KustoClient(kcsb) as kusto:
            if args.action == "schema":
                for command in schema():
                    kusto.execute_mgmt(args.database, command)
            else:
                probe(args, credential, lambda q: kusto.execute_query(args.database, q).primary_results[0].rows)


if __name__ == "__main__":
    main()
