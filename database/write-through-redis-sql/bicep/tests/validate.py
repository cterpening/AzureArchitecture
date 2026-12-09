"""Validate the evaluated SQL, managed cache, private coordinator and monitoring configuration."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"


def verify(rows, enabled):
    def group(kind):
        return [r for r in rows if r["type"] == kind]
    sql, = group("Microsoft.Sql/servers")
    admin = sql["properties"]["administrators"]
    assert admin["azureADOnlyAuthentication"] and admin["principalType"] == "Group" and admin["sid"].endswith("2")
    assert sql["properties"]["publicNetworkAccess"] == "Disabled" and sql["properties"]["minimalTlsVersion"] == "1.2"
    assert group("Microsoft.Sql/servers/databases")[0]["sku"]["name"] == "S0"
    assert group("Microsoft.Sql/servers/connectionPolicies")[0]["properties"]["connectionType"] == "Proxy"
    redis, = group("Microsoft.Cache/redisEnterprise")
    assert redis["sku"]["name"] == "Balanced_B3" and redis["properties"]["publicNetworkAccess"] == "Disabled"
    assert redis["properties"]["highAvailability"] == ("Enabled" if enabled else "Disabled")
    props = group("Microsoft.Cache/redisEnterprise/databases")[0]["properties"]
    assert props["accessKeysAuthentication"] == "Disabled" and props["port"] == 10000 and props["clientProtocol"] == "Encrypted"
    assert {r["name"].rsplit("/",1)[1] for r in group("Microsoft.Cache/redisEnterprise/databases/accessPolicyAssignments")} == {"api","worker"}
    app, worker = sorted(group("Microsoft.Web/sites"), key=lambda r: r["name"])
    assert app["kind"] == "app,linux" and worker["kind"] == "functionapp,linux"
    assert worker["properties"]["publicNetworkAccess"] == "Disabled"
    for r in (app, worker):
        assert r["properties"]["httpsOnly"] and r["identity"]["type"] == "SystemAssigned"
        assert r["properties"]["virtualNetworkSubnetId"].endswith("/subnets/apps")
        settings = {n["name"]:n["value"] for n in r["properties"]["siteConfig"]["appSettings"]}
        assert settings["API_AUDIENCE"] == SUB and sql["id"] in settings["SQL_HOST"] and redis["id"] in settings["REDIS_HOST"]
        if r == app:
            assert worker["id"] in settings["COORDINATOR_URL"]
        else:
            store, = group("Microsoft.Storage/storageAccounts")
            assert settings["AzureWebJobsStorage__accountName"] == store["name"] and store["properties"]["allowSharedKeyAccess"] is False
    targets = {ep["properties"]["privateLinkServiceConnections"][0]["properties"]["groupIds"][0]:
               ep["properties"]["privateLinkServiceConnections"][0]["properties"]["privateLinkServiceId"]
               for ep in group("Microsoft.Network/privateEndpoints")}
    assert targets == {"sqlServer":sql["id"],"redisEnterprise":redis["id"],"sites":worker["id"]}
    assert {z["name"] for z in group("Microsoft.Network/privateDnsZones")} == {
        "privatelink.database.windows.net","privatelink.redis.azure.net","privatelink.azurewebsites.net"}
    assert len(group("Microsoft.Network/privateDnsZones/virtualNetworkLinks")) == len(group("Microsoft.Network/privateEndpoints/privateDnsZoneGroups")) == 3
    assert len(group("Microsoft.Insights/diagnosticSettings")) == 4 * int(enabled)
    assert len(group("Microsoft.OperationalInsights/workspaces")) == int(enabled)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        shutil.copy(ROOT / "main.bicep", work)
        built = subprocess.run([cli, "build", str(work / "main.bicep"), "--stdout"], capture_output=True, text=True)
        assert built.returncode == 0 and not built.stderr, built.stderr
        sample = (ROOT / "parameters.bicepparam").read_text(encoding="utf-8")
        case = work / "case.bicepparam"
        for enabled in (True, False):
            case.write_text(sample + ("" if enabled else "\nparam enableMonitoring = false\nparam enableHighAvailability = false\n"), encoding="utf-8")
            subprocess.run([cli, "build-params", str(case), "--outfile", str(work/"sample.json")], check=True)
            subprocess.run([cli, "snapshot", str(case), "--mode", "overwrite", "--subscription-id", SUB, "--location", "eastus2", "--resource-group", "rg-test"], check=True)
            snapshot = json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snapshot["diagnostics"], snapshot["diagnostics"]
            verify(snapshot["predictedResources"], enabled)
        case.write_text(sample.replace("00000000-0000-0000-0000-000000000002", "bad"), encoding="utf-8")
        result = subprocess.run([cli, "build-params", str(case), "--stdout"], capture_output=True, text=True)
        assert result.returncode and "BCP" in result.stderr
    print("SQL write-through Bicep compilation, snapshots and invalid administrator check passed.")


if __name__ == "__main__":
    main()
