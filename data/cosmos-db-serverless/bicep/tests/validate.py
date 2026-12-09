"""Exercise the base account, opt-in dependency and real role scopes without an Azure login."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRODUCER = "00000000-0000-0000-0000-000000000001"


def entries(cli, work, template, params, expect_invalid=""):
    case = work / "case.bicepparam"
    case.write_text(f"using './{template}'\n" + params, encoding="utf-8")
    result = subprocess.run([cli, "snapshot", str(case), "--mode", "overwrite", "--subscription-id", PRODUCER,
                             "--resource-group", "rg-test", "--location", "eastus2"], capture_output=True, text=True)
    data = json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))
    if expect_invalid:
        assert expect_invalid in str(data["diagnostics"]) + result.stderr
        return
    assert result.returncode == 0 and not result.stderr, result.stderr
    assert not data["diagnostics"], data["diagnostics"]
    return data["predictedResources"]


def one(resources, suffix):
    found, = [r for r in resources if r["type"].endswith(suffix)]
    return found


def check(cli, work):
    built = subprocess.run([cli, "build", str(work / "main.bicep"), "--stdout"], capture_output=True, text=True)
    assert built.returncode == 0 and not built.stderr, built.stderr
    model = json.loads(built.stdout)["resources"]
    resources = model.values() if isinstance(model, dict) else model
    deployments = {r["name"]: r for r in resources if r["type"].endswith("/deployments")}
    deployment = deployments["contact-outbox"]
    assert "enableOutbox" in deployment["condition"]
    assert any(dep == "database" or "sqlDatabases" in dep for dep in deployment["dependsOn"])
    assert any(dep == "database" or "sqlDatabases" in dep for dep in deployments["cosmos-table-archive"]["dependsOn"])
    subprocess.run([cli, "build-params", str(work / "outbox.bicepparam"), "--outfile", str(work / "example.json")], check=True)
    base = entries(cli, work, "main.bicep", "")
    assert one(base, "/containers")["properties"]["resource"]["partitionKey"]["paths"] == ["/id"]
    assert not any(r["type"].startswith("Microsoft.ServiceBus") or r["type"].endswith("/deployments") for r in base)
    active = entries(cli, work, "main.bicep", f"param outboxProducerObjectId = '{PRODUCER}'")
    assert one(active, "/sites")["kind"] == "functionapp,linux"
    assert any(r["type"].endswith("/sqlRoleAssignments") and r["properties"]["principalId"] == PRODUCER
               and r["properties"]["scope"].endswith("/dbs/db-cosmos/colls/contact-events") for r in active)
    entries(cli, work, "main.bicep", "param outboxProducerObjectId = 'display-name'", expect_invalid="producer principal object ID")

    args = f"param producerObjectId = '{PRODUCER}'\nparam accountName = 'test-account'\nparam databaseName = 'contacts'\n"
    rows = entries(cli, work, "outbox.bicep", args + "param location = 'eastus2'\nparam tags = {}")
    containers = {r["properties"]["resource"]["id"]: r["properties"]["resource"] for r in rows if r["type"].endswith("/containers")}
    assert {k: v["partitionKey"]["paths"] for k, v in containers.items()} == {
        "contact-events": ["/contactId"], "contact-views": ["/contactId"], "outbox-leases": ["/id"]}
    assert containers["contact-events"]["defaultTtl"] == -1 and "defaultTtl" not in containers["contact-views"]
    ns = one(rows, "/namespaces")
    assert ns["sku"]["name"] == "Standard" and ns["properties"]["disableLocalAuth"]
    topic, sub = one(rows, "/topics"), one(rows, "/subscriptions")
    assert topic["properties"]["requiresDuplicateDetection"] and topic["properties"]["duplicateDetectionHistoryTimeWindow"] == "PT10M"
    assert sub["properties"]["requiresSession"] and sub["properties"]["maxDeliveryCount"] == 10
    assert sub["properties"]["deadLetteringOnMessageExpiration"] and sub["properties"]["defaultMessageTimeToLive"] == "P14D"
    worker, host = one(rows, "/sites"), one(rows, "/storageAccounts")
    assert worker["identity"]["type"] == "SystemAssigned" and worker["properties"]["httpsOnly"]
    assert not host["properties"]["allowSharedKeyAccess"] and one(rows, "/serverfarms")["sku"]["name"] == "S1"
    settings = {i["name"]:i["value"] for i in worker["properties"]["siteConfig"]["appSettings"]}
    assert settings["DATABASE"] == "contacts" and settings["AzureWebJobsStorage__accountName"] == host["name"]
    assert settings["BUS__fullyQualifiedNamespace"] == ns["name"] + ".servicebus.windows.net"
    roles = {r["properties"]["roleDefinitionId"].rsplit("/", 1)[1]:r for r in rows if r["type"].endswith("/roleAssignments")}
    for role_id, target in [("69a216fc-b8fb-44d8-bc22-1f3c2cd27a39", topic), ("4f6d3b9b-027b-4f4c-9142-0e5a2a2247e0", sub),
                            ("b7e6dc6d-f1e8-4753-8033-0f276bb0955b", host)]:
        grant = roles.pop(role_id)
        assert grant["id"].startswith(target["id"] + "/providers/") and worker["id"] in grant["properties"]["principalId"]
    assert not roles
    grants = [r["properties"] for r in rows if r["type"].endswith("/sqlRoleAssignments")]
    assert len(grants) == 4
    assert {(g["scope"].split("/dbs/")[1], g["roleDefinitionId"][-1], g["principalId"] == PRODUCER) for g in grants} == {
        ("contacts/colls/contact-events", "2", True), ("contacts/colls/contact-events", "1", False),
        ("contacts/colls/contact-views", "2", False), ("contacts/colls/outbox-leases", "2", False)}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        for name in ("main.bicep", "outbox.bicep", "outbox.bicepparam", "archive.bicep", "archive.bicepparam"):
            shutil.copy(ROOT / name, work)
        cli = parser.parse_args().bicep
        check(cli, work)
        from archive_checks import check_archive
        check_archive(cli, work, entries, PRODUCER)
    print("Base account, transactional outbox and archive Bicep checks passed.")


if __name__ == "__main__":
    main()
