"""Check the compiled Batch pool configuration without an Azure account."""

import argparse
import json
from pathlib import Path
import subprocess


def verify(template):
    os_type = template["parameters"]["osType"]
    assert os_type["defaultValue"] == "Linux"
    assert set(os_type["allowedValues"]) == {"Linux", "Windows"}
    resources = template["resources"]
    if isinstance(resources, dict):
        resources = resources.values()
    pool, = [r for r in resources if r["type"] == "Microsoft.Batch/batchAccounts/pools"]
    config = pool["properties"]["deploymentConfiguration"]["virtualMachineConfiguration"]
    assert config == "[variables('poolImages')[parameters('osType')]]"
    expected = {
        "Linux": ("Canonical", "ubuntu-24_04-lts", "server", "batch.node.ubuntu 24.04"),
        "Windows": ("MicrosoftWindowsServer", "WindowsServer", "2022-datacenter", "batch.node.windows amd64"),
    }
    for os_name, (publisher, offer, sku, agent) in expected.items():
        image = template["variables"]["poolImages"][os_name]
        assert image["imageReference"] == {"publisher": publisher, "offer": offer, "sku": sku, "version": "latest"}
        assert image["nodeAgentSkuId"] == agent, f"Incorrect Batch node agent for {os_name}"
    assert "'commandLine', parameters('startTaskCommand')" in pool["properties"]["startTask"]
    command = template["parameters"]["startTaskCommand"]["defaultValue"]
    assert command.startswith("[if(equals(parameters('osType'), 'Linux'), '/bin/bash ")
    assert command.endswith("', 'cmd /c echo Starting node setup')]")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    source = Path(__file__).resolve().parents[1] / "main.bicep"
    result = subprocess.run(
        [parser.parse_args().bicep, "build", str(source), "--no-restore", "--stdout"],
        check=True, stdout=subprocess.PIPE, encoding="utf-8",
    )
    verify(json.loads(result.stdout))
