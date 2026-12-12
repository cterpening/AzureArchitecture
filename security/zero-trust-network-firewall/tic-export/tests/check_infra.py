"""Compile and inspect the firewall export template and its matching receiver permissions."""

import argparse
import json
from pathlib import Path
import subprocess


def run(cli):
    path = Path(__file__).resolve().parents[1] / "bicep/main.bicep"
    resources = json.loads(
        subprocess.check_output([cli, "build", str(path), "--stdout"], text=True)
    )["resources"]

    def one(kind):
        (r,) = [r for r in resources if r["type"].endswith("/" + kind)]
        return r

    export = one("diagnosticSettings")
    assert "Microsoft.Network/azureFirewalls" in export["scope"]
    dest = export["properties"]
    assert (
        dest["logs"] == [{"category": "AzureFirewallNetworkRule", "enabled": True}]
        and dest["eventHubName"] == "tic-firewall-pilot"
    )
    assert (
        "Microsoft.EventHub/namespaces/authorizationRules"
        in dest["eventHubAuthorizationRuleId"]
    )
    assert "tic-firewall-pilot" in one("roleAssignments")["scope"]
    assert (
        "a638d3c7-ab3a-418d-83e6-5f17a39d4fde"
        in one("roleAssignments")["properties"]["roleDefinitionId"]
    )
    assert "agency-witness" in one("consumergroups")["name"]
    assert (
        one("eventhubs")["properties"]["retentionDescription"]["retentionTimeInHours"]
        == 48
    )
    print(
        "Verified source, export category, destination, retention and receiver scope."
    )


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--bicep", default="bicep")
    run(p.parse_args().bicep)
