"""Evaluate private endpoint, DNS and pipeline contracts in both Bicep deployments."""
import argparse
import ipaddress
import json
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
ZONES = {
    "dataFactory": ("privatelink.datafactory.azure.net", "Microsoft.DataFactory/factories/adf-private-test"),
    "portal": ("privatelink.adf.azure.com", "Microsoft.DataFactory/factories/adf-private-test"),
    "sqlServer": ("privatelink.database.windows.net", "Microsoft.Sql/servers/sql-finance-ingest-123"),
    "dfs": ("privatelink.dfs.core.windows.net", "Microsoft.Storage/storageAccounts/stfinanceingest123"),
    "blob": ("privatelink.blob.core.windows.net", "Microsoft.Storage/storageAccounts/stfinanceingest123"),
}


def verify(resources):
    by_kind = {}
    for resource in resources:
        by_kind.setdefault(resource["type"].lower(), []).append(resource)
    def one(kind):
        [resource] = by_kind[kind.lower()]
        return resource["properties"]
    for kind in ("Microsoft.DataFactory/factories", "Microsoft.Sql/servers", "Microsoft.Storage/storageAccounts"):
        assert one(kind)["publicNetworkAccess"] == "Disabled", kind
    assert one("Microsoft.Sql/servers")["administrators"]["azureADOnlyAuthentication"]
    assert one("Microsoft.Storage/storageAccounts")["allowSharedKeyAccess"] is False
    vnet = one("Microsoft.Network/virtualNetworks")
    net = ipaddress.ip_network(vnet["addressSpace"]["addressPrefixes"][0])
    subnets = {s["name"]: ipaddress.ip_network(s["properties"]["addressPrefix"]) for s in vnet["subnets"]}
    assert set(subnets) == {"runtime", "endpoints"} and set(subnets.values()) == set(net.subnets())
    assert all(not s["properties"]["defaultOutboundAccess"] for s in vnet["subnets"])
    links = by_kind["microsoft.network/privatednszones/virtualnetworklinks"]
    groups = by_kind["microsoft.network/privateendpoints/privatednszonegroups"]
    endpoints = by_kind["microsoft.network/privateendpoints"]
    assert len(links) == len(groups) == len(endpoints) == len(ZONES)
    for endpoint in endpoints:
        properties = endpoint["properties"]
        [connection] = properties["privateLinkServiceConnections"]
        [group] = connection["properties"]["groupIds"]
        zone, target = ZONES[group]
        assert connection["properties"]["privateLinkServiceId"].endswith(target)
        vnet_id, _, subnet_name = properties["subnet"]["id"].rpartition("/subnets/")
        assert subnet_name == "endpoints"
        [binding] = [g for g in groups if g["id"].startswith(endpoint["id"] + "/")]
        [dns] = binding["properties"]["privateDnsZoneConfigs"]
        zone_id = dns["properties"]["privateDnsZoneId"]
        assert zone_id.endswith("/privateDnsZones/" + zone)
        [link] = [l for l in links if l["id"].startswith(zone_id + "/")]
        assert link["properties"]["virtualNetwork"]["id"] == vnet_id
    assert one("Microsoft.DataFactory/factories/integrationRuntimes")["type"] == "SelfHosted"
    services = by_kind["microsoft.datafactory/factories/linkedservices"]
    assert {s["properties"]["type"] for s in services} == {"AzureSqlDatabase", "AzureBlobFS"}
    assert all(s["properties"]["connectVia"]["referenceName"] == "FinanceSourceRuntime" for s in services)
    [copy] = one("Microsoft.DataFactory/factories/pipelines")["activities"]
    assert copy["type"] == "Copy"
    assert copy["typeProperties"]["source"]["sqlReaderStoredProcedureName"] == "dbo.ReadFinanceBatch"
    assert copy["typeProperties"]["sink"]["type"] == "JsonSink"
    [grant] = by_kind["microsoft.authorization/roleassignments"]
    assert "/blobServices/default/containers/raw'," in grant["id"]
    assert grant["properties"]["roleDefinitionId"].endswith("ba92f5b4-2d11-453d-a403-e96b0029c9fe")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    config = json.loads((ROOT / "hardened/config.example.json").read_text())
    with tempfile.TemporaryDirectory() as temp:
        folder = Path(temp)
        (folder / "config.json").write_text(json.dumps(config))
        for variant in ("bicep", "AVM_Bicep"):
            template = folder / "template.json"
            subprocess.run([args.bicep, "build", str(ROOT / variant / "main.bicep"), "--outfile", str(template)], check=True)
            params = folder / "private.bicepparam"
            params.write_text("using './template.json'\nparam factoryName = 'adf-private-test'\nparam privateFinance = loadJsonContent('./config.json')\n")
            subprocess.run([args.bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                            "--resource-group", "rg-private", "--subscription-id", "00000000-0000-0000-0000-000000000001",
                            "--tenant-id", "00000000-0000-0000-0000-000000000002"], check=True)
            result = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not result["diagnostics"], result["diagnostics"]
            verify(result["predictedResources"])
            print(variant, "passed the private route, DNS binding and copy configuration checks.")


if __name__ == "__main__":
    main()
