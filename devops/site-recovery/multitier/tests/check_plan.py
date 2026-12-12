"""Evaluate the full parent template with a four-VM regional recovery contract."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--variant", choices=["bicep", "AVM_Bicep"], default="bicep")
    args = parser.parse_args()
    cli = args.bicep
    root = Path(__file__).resolve().parents[2]
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        subprocess.run(
            [
                cli,
                "build",
                str(root / args.variant / "main.bicep"),
                "--outfile",
                str(work / "plan.json"),
            ],
            check=True,
        )
        params = work / "case.bicepparam"
        base = {
            "dnsLabel": "orderproof",
            "primaryHost": "east.example.test",
            "secondaryHost": "west.example.test",
            "dataItems": ["sql"],
            "businessItems": ["api-a", "api-b"],
            "webItems": ["web"],
        }

        def snapshot(configuration):
            (work / "input.json").write_text(json.dumps(configuration))
            params.write_text(
                "using './plan.json'\nparam multitierRecovery = loadJsonContent('./input.json')\n"
            )
            result = subprocess.run(
                [
                    cli,
                    "snapshot",
                    str(params),
                    "--mode",
                    "overwrite",
                    "--location",
                    "westus2",
                    "--resource-group",
                    "rg-dr",
                    "--subscription-id",
                    "00000000-0000-0000-0000-000000000001",
                ],
                capture_output=True,
                text=True,
            )
            return result, json.loads(
                params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
            )

        cmd, valid = snapshot(base)
        assert cmd.returncode == 0 and not valid["diagnostics"], (
            cmd.stderr,
            valid["diagnostics"],
        )
        resources = valid["predictedResources"]
        plan = next(
            r for r in resources if r["type"].endswith("/replicationRecoveryPlans")
        )
        props = plan["properties"]
        assert props["primaryFabricId"].endswith("/fabric-primary") and props[
            "recoveryFabricId"
        ].endswith("/fabric-secondary")
        groups = props["groups"]
        assert [g["groupType"] for g in groups] == [
            "Shutdown",
            "Failover",
            "Boot",
            "Boot",
            "Boot",
        ]
        for group, items in zip(groups[2:], [["sql"], ["api-a", "api-b"], ["web"]]):
            assert [
                i["id"].split("/")[-1] for i in group["replicationProtectedItems"]
            ] == items
            assert all(
                "/replicationProtectionContainers/pc-primary/replicationProtectedItems/"
                in i["id"]
                for i in group["replicationProtectedItems"]
            )
        gate = groups[2]["endGroupActions"][0]
        assert (
            gate["customDetails"]["instanceType"] == "ManualActionDetails"
            and "watermark" in gate["customDetails"]["description"]
        )
        assert set(gate["failoverDirections"]) == {
            "PrimaryToRecovery",
            "RecoveryToPrimary",
        }
        traffic = next(
            r["properties"]
            for r in resources
            if r["type"].lower() == "microsoft.network/trafficmanagerprofiles"
        )
        assert (
            traffic["trafficRoutingMethod"] == "Priority"
            and traffic["dnsConfig"]["ttl"] == 30
        )
        assert (
            traffic["monitorConfig"]["path"] == "/ready"
            and traffic["monitorConfig"]["protocol"] == "HTTPS"
        )
        endpoints = [
            r["properties"]
            for r in resources
            if r["type"].lower().endswith("/externalendpoints")
        ]
        assert sorted((e["priority"], e["target"]) for e in endpoints) == [
            (1, base["primaryHost"]),
            (2, base["secondaryHost"]),
        ]
        for bad in [{"webItems": ["sql"]}, {"secondaryHost": base["primaryHost"]}]:
            cmd, rejected = snapshot({**base, **bad})
            assert cmd.returncode != 0 or rejected["diagnostics"], bad
    print(
        "Three ordered boot groups, bidirectional database approval, HTTPS traffic probes and both failure cases passed."
    )


if __name__ == "__main__":
    main()
