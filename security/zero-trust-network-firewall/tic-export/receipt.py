"""Collect two scoped network-rule witnesses from the pilot Event Hubs consumer group."""

import argparse
import asyncio
import hashlib
import ipaddress
import json
import os
import re
from datetime import datetime, timedelta, timezone
from pathlib import Path


def instant(text):
    value = datetime.fromisoformat(text.replace("Z", "+00:00"))
    if value.tzinfo is None:
        raise ValueError("Use an ISO-8601 timestamp with a timezone.")
    return value.astimezone(timezone.utc)


def flow_key(protocol, source, sport, destination, dport, action):
    ports = (int(sport), int(dport))
    if (
        protocol not in {"TCP", "UDP"}
        or action not in {"Allow", "Deny"}
        or not all(0 < p <= 65535 for p in ports)
    ):
        raise ValueError("Invalid pilot flow.")
    return (
        protocol,
        str(ipaddress.IPv4Address(source)),
        ports[0],
        str(ipaddress.IPv4Address(destination)),
        ports[1],
        action,
    )


MESSAGE = re.compile(
    r"^(TCP|UDP) request from ([0-9.]+):([0-9]+) to ([0-9.]+):([0-9]+)\. Action: (Allow|Deny)(?:\.|$)"
)
FIREWALL = re.compile(
    r"/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\.Network/azureFirewalls/[^/]+",
    re.I,
)


class Witness:
    def __init__(self, profile):
        self.resource = profile["firewall_id"].lower()
        self.start, self.end = map(instant, [profile["start"], profile["end"]])
        if not FIREWALL.fullmatch(
            self.resource
        ) or not self.start < self.end <= self.start + timedelta(minutes=15):
            raise ValueError(
                "Specify a pilot firewall and at most a 15 minute exercise window."
            )
        self.expected = {
            flow_key(**spec): label for label, spec in profile["flows"].items()
        }
        if len(self.expected) != 2 or {key[-1] for key in self.expected} != {
            "Allow",
            "Deny",
        }:
            raise ValueError("Specify one approved flow and one denied flow.")
        self.received = {}
        self.profile_hash = hashlib.sha256(
            json.dumps(profile, sort_keys=True, separators=(",", ":")).encode()
        ).hexdigest()

    def observe(self, payload, partition, position, enqueued):
        if enqueued.tzinfo is None:
            raise ValueError("Broker receipt lacks a timezone.")
        # Diagnostic export can lag behind packet handling.
        if not self.start <= enqueued <= self.end + timedelta(minutes=45):
            return
        batch = json.loads(payload)
        for row in batch.get("records", []):
            if (
                row.get("category") != "AzureFirewallNetworkRule"
                or row.get("resourceId", "").lower() != self.resource
            ):
                continue
            when = instant(row["time"])
            match = MESSAGE.match(row.get("properties", {}).get("msg", ""))
            if (
                not self.start <= when <= self.end
                or when > enqueued + timedelta(minutes=1)
                or not match
            ):
                continue
            try:
                label = self.expected.get(flow_key(*match.groups()))
            except ValueError:
                continue
            if label is not None and label not in self.received:
                raw = json.dumps(row, sort_keys=True, separators=(",", ":")).encode()
                self.received[label] = {
                    "event_utc": when.isoformat(),
                    "broker_utc": enqueued.isoformat(),
                    "partition": str(partition),
                    "position": str(position),
                    "record_sha256": hashlib.sha256(raw).hexdigest(),
                }

    def report(self, namespace, hub):
        missing = sorted(set(self.expected.values()) - self.received.keys())
        return {
            "complete": not missing,
            "missing": missing,
            "profile_sha256": self.profile_hash,
            "destination": namespace + "/" + hub,
            "consumer_group": "agency-witness",
            "receipts": self.received,
        }


async def collect(witness, namespace, seconds):
    from azure.eventhub.aio import EventHubConsumerClient
    from azure.identity.aio import ManagedIdentityCredential

    if not re.fullmatch(r"[a-z0-9][a-z0-9-]{4,48}[a-z0-9]", namespace):
        raise ValueError("Supply the pilot Event Hubs namespace label.")
    hub = "tic-firewall-pilot"
    done = asyncio.Event()

    async def on_event(context, event):
        if event is not None:
            witness.observe(
                event.body_as_str(),
                context.partition_id,
                event.sequence_number,
                event.enqueued_time,
            )
            if len(witness.received) == 2:
                done.set()

    async with ManagedIdentityCredential(
        client_id=os.environ["AZURE_CLIENT_ID"]
    ) as credential:
        async with EventHubConsumerClient(
            fully_qualified_namespace=namespace + ".servicebus.windows.net",
            consumer_group="agency-witness",
            credential=credential,
            eventhub_name=hub,
        ) as client:
            reader = asyncio.create_task(
                client.receive(
                    on_event,
                    starting_position=witness.start,
                    starting_position_inclusive=True,
                )
            )
            completed = asyncio.create_task(done.wait())
            try:
                tasks, _ = await asyncio.wait(
                    [reader, completed],
                    timeout=seconds,
                    return_when=asyncio.FIRST_COMPLETED,
                )
                if reader in tasks:
                    await reader
            finally:
                for task in [reader, completed]:
                    task.cancel()
                await asyncio.gather(reader, completed, return_exceptions=True)
    return witness.report(namespace, hub)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", type=Path)
    parser.add_argument("--namespace", required=True)
    parser.add_argument("--wait-seconds", type=int, default=180)
    args = parser.parse_args()
    if not 1 <= args.wait_seconds <= 3600:
        parser.error("Wait between one second and one hour.")
    result = asyncio.run(
        collect(
            Witness(json.loads(args.profile.read_text())),
            args.namespace,
            args.wait_seconds,
        )
    )
    print(json.dumps(result, indent=2))
    raise SystemExit(0 if result["complete"] else 2)
