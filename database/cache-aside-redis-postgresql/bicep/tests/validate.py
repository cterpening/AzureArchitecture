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
    pg, = by_type("Microsoft.DBforPostgreSQL/flexibleServers")
    props = pg["properties"]
    assert props["version"] == "17" and props["network"]["publicNetworkAccess"] == "Disabled"
    assert props["authConfig"]["activeDirectoryAuth"] == "Enabled" and props["authConfig"]["passwordAuth"] == "Disabled"
    assert props["highAvailability"]["mode"] == ("ZoneRedundant" if high_availability else "Disabled")
    admin, = by_type("Microsoft.DBforPostgreSQL/flexibleServers/administrators")
    assert admin["properties"]["principalType"] == "Group"
    assert len(by_type("Microsoft.DBforPostgreSQL/flexibleServers/databases")) == 1
    eps = by_type("Microsoft.Network/privateEndpoints")
    assert {ep["properties"]["privateLinkServiceConnections"][0]["properties"]["groupIds"][0] for ep in eps} == {"postgresqlServer", "redisEnterprise"}
    assert {z["name"] for z in by_type("Microsoft.Network/privateDnsZones")} == {"privatelink.postgres.database.azure.com", "privatelink.redis.azure.net"}
    assert len(by_type("Microsoft.Network/privateDnsZones/virtualNetworkLinks")) == len(by_type("Microsoft.Network/privateEndpoints/privateDnsZoneGroups")) == 2
    site, = by_type("Microsoft.Web/sites")
    cfg = site["properties"]["siteConfig"]
    settings = {x["name"]: x["value"] for x in cfg["appSettings"]}
    assert site["identity"]["type"] == "SystemAssigned" and site["properties"]["httpsOnly"]
    assert site["properties"]["virtualNetworkSubnetId"].endswith("/subnets/apps")
    assert cfg["alwaysOn"] and cfg["linuxFxVersion"] == "PYTHON|3.12" and "api:app" in cfg["appCommandLine"]
    assert {"REDIS_HOST", "PGHOST", "PGDATABASE", "PGUSER", "TENANT_ID", "API_AUDIENCE"} <= settings.keys()
    assert len(by_type("Microsoft.Cache/redisEnterprise/databases/accessPolicyAssignments")) == 1
    assert len(by_type("Microsoft.Insights/diagnosticSettings")) == 3 * int(monitoring)
    assert len(by_type("Microsoft.OperationalInsights/workspaces")) == int(monitoring)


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
        params.write_text(defaults.replace("00000000-0000-0000-0000-000000000002", "demo"), encoding="utf-8")
        invalid = subprocess.run([args.bicep, "build-params", str(params), "--stdout"], capture_output=True, text=True)
        assert invalid.returncode and "BCP" in invalid.stderr, invalid.stderr
    print("Managed Redis and PostgreSQL default, opt-out and invalid administrator checks passed.")


if __name__ == "__main__":
    main()
