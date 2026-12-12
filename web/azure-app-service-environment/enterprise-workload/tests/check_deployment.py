"""Evaluate the Azure enterprise App Service workload and its service-to-service permissions."""
import argparse
import base64
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"
REGISTRATIONS = {"web": "00000000-0000-0000-0000-000000000011", "api": "00000000-0000-0000-0000-000000000012"}
BASE = {"location": "eastus2", "name": "enterprisesample", "listenerHost": "catalog.example.com",
        "certificateIdentityId": f"/subscriptions/{SUB}/resourceGroups/certs/providers/Microsoft.ManagedIdentity/userAssignedIdentities/tls",
        "certificateSecretUri": "https://fixture.vault.azure.net/secrets/tls", "appRegistrations": REGISTRATIONS}


def snapshot(cli, work, params, rejected=None):
    part = work / "case.bicepparam"
    part.write_text("using './main.json'\n" + "".join(f"param {k} = json('{json.dumps(v)}')\n" for k, v in params.items()), encoding="utf-8")
    result = subprocess.run([cli, "snapshot", str(part), "--mode", "overwrite", "--subscription-id", SUB, "--resource-group",
                             "rg-enterprisesample", "--location", params["location"], "--tenant-id", "00000000-0000-0000-0000-000000000099"],
                            text=True, capture_output=True)
    if rejected:
        assert result.returncode and rejected in result.stdout + result.stderr, result.stdout + result.stderr
        return
    assert result.returncode == 0, result.stdout + result.stderr
    return json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]


def kind(graph, short):
    return [r for r in graph if r["type"].split("/")[-1].lower() == short.lower()]


def verify(graph, zonal=False):
    ase, = kind(graph, "hostingEnvironments")
    db, = kind(graph, "databaseAccounts")
    items, = kind(graph, "containers")
    role, = kind(graph, "sqlRoleAssignments")
    pe, = [r for r in kind(graph, "privateEndpoints") if r["name"] == "pe-enterprisesample"]
    group, = [r for r in kind(graph, "privateDnsZoneGroups") if r["id"].startswith(pe["id"] + "/")]
    plan, = kind(graph, "serverfarms")
    gw, = kind(graph, "applicationGateways")
    waf, = kind(graph, "ApplicationGatewayWebApplicationFirewallPolicies")
    fw, = kind(graph, "azureFirewalls")
    rt, = kind(graph, "routeTables")
    p = gw["properties"]
    assert p["httpListeners"][0]["properties"]["hostName"] == BASE["listenerHost"]
    assert p["sslCertificates"][0]["properties"]["keyVaultSecretId"] == BASE["certificateSecretUri"]
    assert p["firewallPolicy"]["id"] == waf["id"] and waf["properties"]["policySettings"]["mode"] == "Prevention"
    paths = p["urlPathMaps"][0]["properties"]
    assert paths["defaultBackendAddressPool"]["id"].endswith("/sink")
    rule, = paths["pathRules"]
    assert rule["properties"]["paths"] == ["/catalog"] and rule["properties"]["backendAddressPool"]["id"].endswith("/app")
    assert p["probes"][0]["properties"]["path"] == "/health" and p["probes"][0]["properties"]["match"]["statusCodes"] == ["200"]
    assert p["backendHttpSettingsCollection"][0]["properties"]["protocol"] == "Https"
    sites = {r["name"].split("-")[0]: r for r in kind(graph, "sites")}
    assert sites["web"]["id"] in p["backendAddressPools"][0]["properties"]["backendAddresses"][0]["fqdn"]
    assert ase["properties"]["internalLoadBalancingMode"] == "Web, Publishing"
    assert plan["properties"]["hostingEnvironmentProfile"]["id"] == ase["id"] and plan["sku"]["name"] == "I1v2"
    assert {r["name"].split("/")[-1] for r in kind(graph, "A")} == {"@", "*", "*.scm"}
    assert all(ase["id"] in r["properties"]["aRecords"] and "internalInboundIpAddresses" in r["properties"]["aRecords"] for r in kind(graph, "A"))
    assert fw["id"] in rt["properties"]["routes"][0]["properties"]["nextHopIpAddress"]
    subnet, = [s for s in kind(graph, "subnets") if s["name"].endswith("/apps")]
    assert subnet["properties"]["routeTable"]["id"] == rt["id"] and ase["properties"]["virtualNetwork"]["id"] == subnet["id"]
    fw_rule, = fw["properties"]["networkRuleCollections"][0]["properties"]["rules"]
    assert fw_rule["sourceAddresses"] == ["10.68.3.0/24"] and fw_rule["protocols"] == ["TCP"] and fw_rule["destinationAddresses"] == ["AzureActiveDirectory"] and fw_rule["destinationPorts"] == ["443"]
    identities = {r["name"].split("-")[-1]: r["id"] for r in kind(graph, "userAssignedIdentities")}
    auth = {r["name"].split("-")[0]: r["properties"] for r in kind(graph, "config")}
    for name, site in sites.items():
        props = site["properties"]
        conf = props["siteConfig"]
        assert site["identity"]["userAssignedIdentities"] == {identities[name]: {}}
        assert props["httpsOnly"] and props["serverFarmId"] == plan["id"] and conf["linuxFxVersion"] == "NODE|24-lts"
        assert conf["ipSecurityRestrictionsDefaultAction"] == "Deny" and conf["scmIpSecurityRestrictionsUseMain"]
        assert conf["ipSecurityRestrictions"][0]["ipAddress"] == ("10.68.0.0/24" if name == "web" else "10.68.3.0/24")
        assert auth[name]["globalValidation"] == {"requireAuthentication": True, "unauthenticatedClientAction": "Return401", "excludedPaths": ["/health"] if name == "web" else []}
        provider = auth[name]["identityProviders"]["azureActiveDirectory"]
        assert provider["registration"]["clientId"] == REGISTRATIONS[name]
        assert "api://" + REGISTRATIONS[name] in provider["validation"]["allowedAudiences"]
        config = {s["name"]: s["value"] for s in conf["appSettings"]}
        assert base64.b64decode(config["APP_SOURCE_B64"]) == (ROOT / "app.cjs").read_bytes()
        assert '"$APP_SOURCE_B64" | base64 -d' in conf["appCommandLine"]
        assert config["APP_ROLE"] == name and identities[name] in config["IDENTITY_CLIENT_ID"]
        if name == "web":
            assert config["API_URL"] == "https://api-enterprisesample.ase-enterprisesample.appserviceenvironment.net"
            assert config["API_RESOURCE"] == "api://" + REGISTRATIONS["api"]
        else:
            assert db["id"] in config["COSMOS_URL"]
            assert identities["web"] in provider["validation"]["defaultAuthorizationPolicy"]["allowedApplications"][0]
    assert role["properties"]["roleDefinitionId"].endswith("/00000000-0000-0000-0000-000000000001") and identities["api"] in role["properties"]["principalId"]
    assert role["properties"]["scope"] == db["id"] + "/dbs/catalog/colls/items"
    assert items["properties"]["resource"]["partitionKey"]["paths"] == ["/partition"]
    assert db["properties"]["publicNetworkAccess"] == "Disabled" and db["properties"]["disableLocalAuth"]
    connection, = pe["properties"]["privateLinkServiceConnections"]
    assert connection["properties"] == {"privateLinkServiceId": db["id"], "groupIds": ["Sql"]}
    assert group["properties"]["privateDnsZoneConfigs"][0]["properties"]["privateDnsZoneId"].endswith("/privatelink.documents.azure.com")
    assert len(kind(graph, "diagnosticSettings")) == (5 if zonal else 4)
    assert ase["properties"]["zoneRedundant"] == plan["properties"]["zoneRedundant"] == db["properties"]["locations"][0]["isZoneRedundant"] == zonal
    assert plan["sku"]["capacity"] == (3 if zonal else 2)
    for target in [gw, fw, *kind(graph, "publicIPAddresses")]:
        assert (target.get("zones") or []) == (["1", "2", "3"] if zonal else [])
    caches = kind(graph, "redisEnterprise")
    web_config = {s["name"]: s["value"] for s in sites["web"]["properties"]["siteConfig"]["appSettings"]}
    if zonal:
        cache, = caches
        cache_db, = [r for r in kind(graph, "databases") if r["id"].startswith(cache["id"] + "/")]
        db_settings = cache_db["properties"]
        assert cache["properties"]["highAvailability"] == "Enabled" and cache["properties"]["publicNetworkAccess"] == "Disabled"
        assert db_settings["clientProtocol"] == "Encrypted" and db_settings["accessKeysAuthentication"] == "Disabled" and db_settings["port"] == 10000
        account, = kind(graph, "accessPolicyAssignments")
        assert account["id"].startswith(cache_db["id"] + "/") and identities["web"] in account["properties"]["user"]["objectId"]
        cache_pe, = [r for r in kind(graph, "privateEndpoints") if r != pe]
        assert cache_pe["properties"]["privateLinkServiceConnections"][0]["properties"] == {"privateLinkServiceId": cache["id"], "groupIds": ["redisEnterprise"]}
        reg, = [r for r in kind(graph, "privateDnsZoneGroups") if r["id"].startswith(cache_pe["id"])]
        assert reg["properties"]["privateDnsZoneConfigs"][0]["properties"]["privateDnsZoneId"].endswith("/privatelink.redis.azure.net")
        assert cache["id"] in web_config["REDIS_HOST"] and identities["web"] in web_config["IDENTITY_PRINCIPAL_ID"]
        assert base64.b64decode(web_config["CACHE_SOURCE_B64"]) == (ROOT / "cache.cjs").read_bytes()
    else:
        assert not caches and "REDIS_HOST" not in web_config and "CACHE_SOURCE_B64" not in web_config


def verify_expenses(graph):
    server, = [r for r in graph if r["type"].lower() == "microsoft.sql/servers"]
    data = server["properties"]
    assert data["publicNetworkAccess"] == "Disabled" and data["administrators"]["azureADOnlyAuthentication"]
    assert data["administrators"]["principalType"] == "Group" and data["minimalTlsVersion"] == "1.2"
    private = next(p for p in kind(graph, "privateEndpoints") if p["name"].startswith("pe-expenses"))
    target = private["properties"]["privateLinkServiceConnections"][0]["properties"]
    assert target["privateLinkServiceId"] == server["id"] and target["groupIds"] == ["sqlServer"]
    assert any(z["name"] == "privatelink.database.windows.net" for z in kind(graph, "privateDnsZones"))
    gateway, = kind(graph, "applicationGateways")
    frontend = gateway["properties"]
    paths = {r["name"]: r["properties"] for r in frontend["urlPathMaps"][0]["properties"]["pathRules"]}
    assert paths["external-only"]["paths"] == ["/catalog"] and paths["expenses"]["paths"] == ["/expenses", "/expenses/*"]
    assert paths["expenses"]["backendAddressPool"]["id"].endswith("/expenses") and {p["name"] for p in frontend["backendAddressPools"]} == {"sink", "app", "expenses"}
    sites = [r for r in kind(graph, "sites") if r["name"].startswith("expenses-")]
    assert len(sites) == 2
    for app in sites:
        cfg = app["properties"]["siteConfig"]
        web = app["name"].startswith("expenses-web-")
        assert cfg["ipSecurityRestrictionsDefaultAction"] == cfg["scmIpSecurityRestrictionsDefaultAction"] == "Deny"
        assert cfg["ipSecurityRestrictions"][0]["ipAddress"] == ("10.68.0.0/24" if web else "10.68.3.0/24")
        assert not cfg["scmIpSecurityRestrictionsUseMain"] and cfg["scmIpSecurityRestrictions"][0]["ipAddress"] == "10.68.4.0/27"
        assert cfg["appCommandLine"] == "node server.cjs" and app["properties"]["httpsOnly"]
    auth = next(r for r in kind(graph, "config") if r["name"].startswith("expenses-directory"))
    allowed = auth["properties"]["identityProviders"]["azureActiveDirectory"]["validation"]["defaultAuthorizationPolicy"]["allowedApplications"]
    assert len(allowed) == 1 and "id-expenses-web-" in allowed[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        subprocess.run([args.bicep, "build", str(ROOT / "bicep/main.bicep"), "--outfile", str(work / "main.json")], check=True)
        verify(snapshot(args.bicep, work, BASE))
        verify(snapshot(args.bicep, work, BASE | {"highAvailability": True}), zonal=True)
        snapshot(args.bicep, work, BASE | {"appRegistrations": {"web": REGISTRATIONS["web"], "api": REGISTRATIONS["web"]}}, "distinct web and API")
        snapshot(args.bicep, work, BASE | {"certificateSecretUri": BASE["certificateSecretUri"] + "/version"}, "versionless Key Vault")
        verify_expenses(snapshot(args.bicep, work, BASE | {"expenseSqlAdmin": {"login": "expense-admin", "objectId": SUB}}))
        snapshot(args.bicep, work, BASE | {"expenseSqlAdmin": {"login": "", "objectId": "wrong"}}, "named SQL administrator group")
        print("Verified standard, zonal and expense snapshots, WAF-to-app isolation, Entra-only private SQL, private SCM access and three rejected inputs.")


if __name__ == "__main__":
    main()
