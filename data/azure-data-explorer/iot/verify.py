"""Check both ARM deployment shapes and the telemetry sample against the actual Kusto mapping."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
SUBSCRIPTION = "00000000-0000-0000-0000-000000000001"


def snapshot(cli, template, values):
    inputs = template.with_name("inputs.json")
    inputs.write_text(json.dumps(values), encoding="utf-8")
    case = template.with_suffix(".bicepparam")
    params = [f"param {name} = loadJsonContent('./inputs.json').{name}" for name in values]
    case.write_text("\n".join(["using './main.json'", *params, ""]), encoding="utf-8")
    subprocess.run([cli, "snapshot", str(case), "--mode", "overwrite", "--subscription-id", SUBSCRIPTION,
                    "--resource-group", "rg-analytics", "--location", "eastus2",
                    "--deployment-name", "telemetry-test"], check=True)
    result = json.loads(case.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
    assert not result["diagnostics"], result["diagnostics"]
    return {r["type"].lower(): r for r in result["predictedResources"]}


def check(cli, source_file):
    with tempfile.TemporaryDirectory() as directory:
        template = Path(directory) / "main.json"
        subprocess.run([cli, "build", str(source_file), "--no-restore", "--outfile", str(template)], check=True)
        resources = json.loads(template.read_text(encoding="utf-8-sig"))["resources"]
        assert {"iotConsumer", "telemetrySchema"} <= set(resources["telemetryConnection"]["dependsOn"])
        standalone = snapshot(cli, template, {})
        assert set(standalone) == {"microsoft.kusto/clusters", "microsoft.kusto/clusters/databases"}
        source = {"hubName": "plant-telemetry", "resourceGroupName": "rg-devices", "policyName": "adx-service"}
        connected = snapshot(cli, template, {"iotSource": source})
    group = connected["microsoft.devices/iothubs/eventhubendpoints/consumergroups"]
    script = connected["microsoft.kusto/clusters/databases/scripts"]["properties"]
    connection = connected["microsoft.kusto/clusters/databases/dataconnections"]["properties"]
    assert len(connected) == 5 and set(standalone) <= set(connected)
    assert connection["iotHubResourceId"].lower() == (
        f"/subscriptions/{SUBSCRIPTION}/resourcegroups/rg-devices/providers/microsoft.devices/iothubs/plant-telemetry"
    ), connection
    assert group["id"].lower() == connection["iotHubResourceId"].lower() + "/eventhubendpoints/events/consumergroups/adxprod-telemetry"
    assert (connection["consumerGroup"], connection["sharedAccessPolicyName"], connection["databaseRouting"],
            connection["dataFormat"]) == ("adxprod-telemetry", "adx-service", "Single", "MULTIJSON")
    kql = script["scriptContent"]
    assert not script["continueOnErrors"] and kql.splitlines() == (HERE / "telemetry.kql").read_text().splitlines()
    table = connection["tableName"]
    mapping = connection["mappingRuleName"]
    assert f".create-merge table {table} (" in kql
    command = f'.create-or-alter table {table} ingestion json mapping "{mapping}" '
    mapping_line, = [line for line in kql.splitlines() if line.startswith(command)]
    fields = json.loads(mapping_line.removeprefix(command).strip("'"))
    reading = json.loads((HERE / "reading.json").read_text())
    projected = {}
    for field in fields:
        path = re.fullmatch(r"\$\.([A-Za-z][A-Za-z0-9]*)", field["Properties"]["Path"])
        assert path, field
        projected[field["column"]] = reading[path.group(1)]
    assert projected == {"EventId": "line-a-0001", "DeviceId": "thermometer-a",
                         "ObservedAt": "2026-12-11T12:00:00Z", "TemperatureC": 21.5}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    for variant in ("bicep", "AVM_Bicep"):
        check(cli, HERE.parent / variant / "main.bicep")
    print("Native and AVM default and connected ARM snapshots and the four mapped telemetry fields passed.")
