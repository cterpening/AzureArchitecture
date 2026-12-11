"""Inspect evaluated Azure resources used by the Kubernetes sensor applications."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--bicep", default="bicep")
    cli = args.parse_args().bicep
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        subprocess.run([cli, "build", str(root / "bicep/sensor-services.bicep"), "--outfile", str(folder / "data.json")], check=True)
        params = folder / "data.bicepparam"
        principal = "00000000-0000-0000-0000-000000000017"
        params.write_text("using './data.json'\nparam cosmosAccountName = 'cos-demo'\nparam postgresServerName = 'pg-demo'\n"
                          f"param workloadPrincipalId = '{principal}'\n")
        subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2", "--resource-group", "rg-data",
                        "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
        data = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        assert not data["diagnostics"], data["diagnostics"]
        resources = {r["type"].lower(): r for r in data["predictedResources"]}
        container = resources["microsoft.documentdb/databaseaccounts/sqldatabases/containers"]
        assert container["id"].endswith("/sqlDatabases/sensorstream/containers/readings")
        assert container["properties"]["resource"]["partitionKey"]["paths"] == ["/sensorId"]
        role = resources["microsoft.documentdb/databaseaccounts/sqlroleassignments"]["properties"]
        assert role["principalId"] == principal and role["scope"].endswith("/dbs/sensorstream/colls/readings")
        assert role["roleDefinitionId"].endswith("/00000000-0000-0000-0000-000000000002")
        assert resources["microsoft.dbforpostgresql/flexibleservers/databases"]["id"].endswith("/pg-demo/databases/sensorstream")
        print("Sensor partition, container-scoped Cosmos grant and PostgreSQL database passed")


if __name__ == "__main__":
    main()
