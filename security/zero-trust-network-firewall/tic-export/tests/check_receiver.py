"""Exercise real SDK client construction and bounded receipt collection without cloud credentials."""

import asyncio
import json
import os
from datetime import datetime, timedelta, timezone
from pathlib import Path
import sys
from types import SimpleNamespace
from unittest.mock import patch

from azure.eventhub.aio import EventHubConsumerClient

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from receipt import Witness, collect


async def main():
    now = datetime.now(timezone.utc)
    profile = json.loads((ROOT / "profile.example.json").read_text())
    profile.update(
        start=(now - timedelta(seconds=10)).isoformat(),
        end=(now + timedelta(minutes=1)).isoformat(),
    )
    rows = []
    for flow in profile["flows"].values():
        msg = "{protocol} request from {source}:{sport} to {destination}:{dport}. Action: {action}.".format(
            **flow
        )
        rows.append(
            {
                "resourceId": profile["firewall_id"],
                "category": "AzureFirewallNetworkRule",
                "time": now.isoformat(),
                "properties": {"msg": msg},
            }
        )

    async def receive(client, on_event, **opts):
        assert (
            client.eventhub_name == "tic-firewall-pilot"
            and opts["starting_position_inclusive"]
        )
        await on_event(
            SimpleNamespace(partition_id="1"),
            SimpleNamespace(
                body_as_str=lambda: json.dumps({"records": rows}),
                sequence_number=7,
                enqueued_time=now,
            ),
        )

    with patch.dict(
        os.environ, AZURE_CLIENT_ID="00000000-0000-0000-0000-000000000001"
    ), patch.object(EventHubConsumerClient, "receive", receive):
        result = await collect(Witness(profile), "pilot-receipts", 2)
    assert result["complete"] and all(
        r["position"] == "7" for r in result["receipts"].values()
    )
    print("Verified the SDK receiver, destination and callback with a local delivery.")


if __name__ == "__main__":
    asyncio.run(main())
