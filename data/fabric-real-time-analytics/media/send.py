"""Send JSONL from a trusted producer to Event Hubs using Microsoft Entra authentication."""
import argparse
import json
import sys


def send(lines, producer, event_type):
    batch = producer.create_batch()
    for line in lines:
        if not line.strip():
            continue
        row = json.loads(line)
        if not isinstance(row.get("Envelope"), dict) or not row["Envelope"].get("sessionId"):
            raise ValueError("Expected an Envelope with a sessionId.")
        data = event_type(json.dumps(row))
        data.content_type = "application/json"
        try:
            batch.add(data)
        except ValueError:
            if not len(batch):
                raise
            producer.send_batch(batch)
            batch = producer.create_batch()
            batch.add(data)
    if len(batch):
        producer.send_batch(batch)


if __name__ == "__main__":
    from azure.eventhub import EventData, EventHubProducerClient
    from azure.identity import DefaultAzureCredential
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--namespace", required=True, help="Fully qualified Event Hubs namespace")
    parser.add_argument("--hub", default="evh-realtime")
    args = parser.parse_args()
    with DefaultAzureCredential() as identity, EventHubProducerClient(
            fully_qualified_namespace=args.namespace, eventhub_name=args.hub, credential=identity) as client:
        send(sys.stdin, client, EventData)
