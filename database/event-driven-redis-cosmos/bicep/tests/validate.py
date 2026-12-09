"""Compile and check both starter configurations using offline Bicep snapshots."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def verify(resources, high_availability, monitoring):
    def by_type(resource_type):
        return [r for r in resources if r["type"] == resource_type]

    redis, = by_type("Microsoft.Cache/redisEnterprise")
    assert redis["sku"]["name"] == "Balanced_B3"
    assert redis["properties"]["highAvailability"] == ("Enabled" if high_availability else "Disabled")
    assert redis["properties"]["publicNetworkAccess"] == "Disabled"
    db, = by_type("Microsoft.Cache/redisEnterprise/databases")
    assert db["properties"] == {"clientProtocol": "Encrypted", "clusteringPolicy": "EnterpriseCluster",
                                "evictionPolicy": "VolatileLRU", "accessKeysAuthentication": "Disabled", "port": 10000}
    cosmos, = by_type("Microsoft.DocumentDB/databaseAccounts")
    assert cosmos["properties"]["disableLocalAuth"] and cosmos["properties"]["publicNetworkAccess"] == "Disabled"
    assert cosmos["properties"]["consistencyPolicy"]["defaultConsistencyLevel"] == "Strong"
    containers = by_type("Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers")
    assert {c["properties"]["resource"]["id"]: c["properties"]["resource"]["partitionKey"]["paths"] for c in containers} == {
        "items": ["/tenantId"], "leases": ["/id"], "failures": ["/tenantId"]}
    endpoints = by_type("Microsoft.Network/privateEndpoints")
    assert {ep["properties"]["privateLinkServiceConnections"][0]["properties"]["groupIds"][0] for ep in endpoints} == {"Sql", "redisEnterprise"}
    zones = by_type("Microsoft.Network/privateDnsZones")
    assert {z["name"] for z in zones} == {"privatelink.redis.azure.net", "privatelink.documents.azure.com"}
    assert len(by_type("Microsoft.Network/privateDnsZones/virtualNetworkLinks")) == len(by_type("Microsoft.Network/privateEndpoints/privateDnsZoneGroups")) == 2
    sites = by_type("Microsoft.Web/sites")
    assert len(sites) == 2
    for site in sites:
        cfg = site["properties"]["siteConfig"]
        settings = {row["name"]: row["value"] for row in cfg["appSettings"]}
        assert site["identity"]["type"] == "SystemAssigned" and site["properties"]["httpsOnly"]
        assert site["properties"]["virtualNetworkSubnetId"].endswith("/subnets/apps")
        assert cfg["alwaysOn"] and cfg["linuxFxVersion"] == "PYTHON|3.12"
        assert {"COSMOS__accountEndpoint", "REDIS_HOST"} <= settings.keys()
        assert ("APPLICATIONINSIGHTS_CONNECTION_STRING" in settings) == monitoring
        if site["kind"] == "functionapp,linux":
            assert "AzureWebJobsStorage__accountName" in settings and settings["FUNCTIONS_WORKER_RUNTIME"] == "python"
        else:
            assert settings["API_AUDIENCE"] == "00000000-0000-0000-0000-000000000001"
            assert "api:app" in cfg["appCommandLine"]
    assert len(by_type("Microsoft.OperationalInsights/workspaces")) == len(by_type("Microsoft.Insights/components")) == int(monitoring)
    exports = by_type("Microsoft.Insights/diagnosticSettings")
    assert len(exports) == 4 * int(monitoring)
    if monitoring:
        assert sum(e["properties"].get("metrics") == [{"category": "AllMetrics", "enabled": True}] for e in exports) == 3
        assert {log["category"] for e in exports for log in e["properties"].get("logs", [])} == {"AppServiceConsoleLogs", "FunctionAppLogs", "DataPlaneRequests"}
    assignments = by_type("Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments")
    pairs = {(a["properties"]["scope"].split("/")[-1], a["properties"]["roleDefinitionId"].split("-")[-1]) for a in assignments}
    assert len(assignments) == 4 and pairs == {("items", "000000000001"), ("items", "000000000002"), ("leases", "000000000002"), ("failures", "000000000002")}
    assert len(by_type("Microsoft.Cache/redisEnterprise/databases/accessPolicyAssignments")) == 2


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        shutil.copyfile(ROOT / "main.bicep", work / "main.bicep")
        defaults = (ROOT / "parameters.bicepparam").read_text(encoding="utf-8")
        for enabled in (True, False):
            params = work / "case.bicepparam"
            params.write_text(defaults + ("" if enabled else "\nparam enableMonitoring = false\nparam enableHighAvailability = false\n"), encoding="utf-8")
            subprocess.run([args.bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                            "--resource-group", "rg-test", "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
            result = json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))
            assert not result["diagnostics"], result["diagnostics"]
            verify(result["predictedResources"], enabled, enabled)
    print("Managed Redis and Cosmos default and opt-out snapshots passed.")


if __name__ == "__main__":
    main()
