"""Evaluate both regional vaults and separately administered Resource Guards without Azure credentials."""

import argparse
import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(HERE))
from profiles import render


def snapshot(cli, template, inputs, work, subscription, location, group):
    subprocess.run(
        [cli, "build", str(template), "--outfile", str(work / "template.json")],
        check=True,
    )
    (work / "inputs.json").write_text(json.dumps(inputs))
    parameters = work / "case.bicepparam"
    parameters.write_text(
        "using './template.json'\nvar cfg = loadJsonContent('./inputs.json')\n"
        + "\n".join("param " + key + " = cfg." + key for key in inputs)
    )
    subprocess.run(
        [
            cli,
            "snapshot",
            str(parameters),
            "--mode",
            "overwrite",
            "--subscription-id",
            subscription,
            "--location",
            location,
            "--resource-group",
            group,
        ],
        check=True,
        stdout=subprocess.DEVNULL,
    )
    result = json.loads(
        parameters.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
    )
    assert not result["diagnostics"], result["diagnostics"]
    return {r["type"]: r for r in result["predictedResources"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--variant", choices=["bicep", "AVM_Bicep"], default="bicep")
    args = parser.parse_args()
    cli = args.bicep
    example = json.loads((HERE / "topology.example.json").read_text())
    for field in ("location", "subscription", "operatorGroup", "guardId"):
        bad = copy.deepcopy(example)
        bad["regions"]["secondary"][field] = bad["regions"]["primary"][field]
        try:
            render(bad)
        except ValueError:
            pass
        else:
            raise AssertionError("Shared " + field + " was accepted")
    example["regions"]["secondary"]["lockAfterTest"] = True
    profiles = render(example)
    with tempfile.TemporaryDirectory() as directory:
        work = Path(directory)
        for role, inputs in profiles.items():
            cfg = example["regions"][role]
            group = "rg-vault-" + role
            resources = snapshot(
                cli,
                HERE.parent / args.variant / "main.bicep",
                inputs["bicep"],
                work,
                cfg["subscription"],
                cfg["location"],
                group,
            )
            vault = resources["Microsoft.RecoveryServices/vaults"]
            assert (
                vault["location"] == cfg["location"]
                and vault["id"].split("/")[2] == cfg["subscription"]
            )
            security = vault["properties"]["securitySettings"]
            assert security["immutabilitySettings"]["state"] == (
                "Locked" if role == "secondary" else "Unlocked"
            )
            assert security["softDeleteSettings"]["softDeleteState"] == "Enabled"
            proxy = resources[
                "Microsoft.RecoveryServices/vaults/backupResourceGuardProxies"
            ]
            assert proxy["properties"]["resourceGuardResourceId"] == cfg["guardId"]
            assignment = resources["Microsoft.Authorization/roleAssignments"]
            assert (
                assignment["id"].lower().startswith(vault["id"].lower() + "/providers/")
            )
            assert assignment["properties"]["principalId"] == cfg["operatorGroup"]
            assert assignment["properties"]["roleDefinitionId"].endswith(
                "00c29273-979b-4161-815c-10b084fb9324"
            )
            item = resources[
                "Microsoft.RecoveryServices/vaults/backupFabrics/protectionContainers/protectedItems"
            ]
            assert (
                item["properties"]["sourceResourceId"].lower()
                == inputs["terraform"]["vm_ids"][0].lower()
            )
            policy = resources["Microsoft.RecoveryServices/vaults/backupPolicies"]
            assert item["properties"]["policyId"] == policy["id"]
            assert (
                policy["properties"]["retentionPolicy"]["dailySchedule"][
                    "retentionDuration"
                ]["count"]
                == 30
            )
            assert resources["Microsoft.Insights/diagnosticSettings"]["properties"][
                "logs"
            ] == [{"categoryGroup": "allLogs", "enabled": True}]
            guard = cfg["guardId"].split("/")
            deployer = "12340000-0000-0000-0000-000000000001"
            guards = snapshot(
                cli,
                HERE / "guard.bicep",
                {
                    "location": cfg["location"],
                    "name": guard[-1],
                    "vaultDeployerObjectId": deployer,
                    "tags": {"Owner": "security"},
                },
                work,
                guard[2],
                cfg["location"],
                guard[4],
            )
            resource = guards["Microsoft.DataProtection/resourceGuards"]
            assert (
                resource["id"].lower() == cfg["guardId"].lower()
                and resource["location"] == vault["location"]
            )
            assert resource["properties"]["vaultCriticalOperationExclusionList"] == []
            reader = guards["Microsoft.Authorization/roleAssignments"]
            assert reader["properties"]["principalId"] == deployer
            assert reader["properties"]["roleDefinitionId"].endswith(
                "acdd72a7-3385-48ef-bd42-f606fba81ae7"
            )
    print(
        "Both independent vaults and their security-owned guards passed. Four shared-domain configurations were rejected."
    )


if __name__ == "__main__":
    main()
