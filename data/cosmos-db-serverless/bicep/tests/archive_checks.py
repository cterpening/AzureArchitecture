"""Check both regional copies, Function identities, roles and expiry staging on the parent entry."""
import subprocess


def check_archive(cli, work, entries, producer):
    subprocess.run([cli, "build-params", str(work / "archive.bicepparam"), "--outfile", str(work / "archive.json")], check=True)
    for active in (False, True):
        options = f"param archive = {{ producerObjectId: '{producer}', secondaryLocation: 'westus2', startPurge: {str(active).lower()} }}"
        rows = entries(cli, work, "main.bicep", options)
        stores = {r["location"]: r for r in rows if r["type"].endswith("/storageAccounts")}
        assert set(stores) == {"eastus2", "westus2"}
        assert all(not s["properties"]["allowSharedKeyAccess"] and not s["properties"]["allowBlobPublicAccess"] for s in stores.values())
        tables = [r for r in rows if r["type"].endswith("/tables")]
        assert {t["id"] for t in tables} == {s["id"] + "/tableServices/default/tables/Archive" for s in stores.values()}
        workers = {r["name"].rsplit("-", 1)[1]:r for r in rows if r["type"].endswith("/sites")}
        assert set(workers) == {"replica", "purger"}
        for role, app in workers.items():
            settings = {i["name"]:i["value"] for i in app["properties"]["siteConfig"]["appSettings"]}
            assert settings["ARCHIVE_ROLE"] == role and settings["AzureWebJobs.purger.Disabled"] == str(not active).lower()
            assert stores["eastus2"]["id"] in settings["PRIMARY_TABLE_ENDPOINT"]
            assert stores["westus2"]["id"] in settings["SECONDARY_TABLE_ENDPOINT"]
            assert settings["AzureWebJobsStorage__accountName"] == stores["eastus2"]["name"] and app["properties"]["httpsOnly"]
        containers = {r["properties"]["resource"]["id"]:r["properties"]["resource"] for r in rows if r["type"].endswith("/containers")}
        assert containers["archive-hot"]["partitionKey"]["paths"] == ["/tenantId"] and "defaultTtl" not in containers["archive-hot"]
        assert all(containers[x]["partitionKey"]["paths"] == ["/id"] for x in ("archive-leases", "archive-scan"))
        roles = [r for r in rows if r["type"].endswith("/roleAssignments")]
        assert len(roles) == 6
        for table in tables:
            for role_name, job in [("0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3", "replica"), ("76199698-9eea-4c19-bc75-cec21354c6b6", "purger")]:
                role, = [g for g in roles if g["id"].startswith(table["id"] + "/providers/") and g["properties"]["roleDefinitionId"].endswith(role_name)]
                assert workers[job]["id"] in role["properties"]["principalId"]
        sql = [r["properties"] for r in rows if r["type"].endswith("/sqlRoleAssignments")]
        def principal(grant):
            return next((role for role, app in workers.items() if app["id"] in grant["principalId"]), grant["principalId"])
        assert {(g["scope"].rsplit("/", 1)[1], g["roleDefinitionId"][-1], principal(g)) for g in sql} == {
            ("archive-hot", "2", producer), ("archive-hot", "1", "replica"), ("archive-hot", "2", "purger"),
            ("archive-leases", "2", "replica"), ("archive-scan", "2", "purger")}
    entries(cli, work, "main.bicep", f"param archive = {{ producerObjectId: '{producer}', secondaryLocation: 'East US 2' }}",
            expect_invalid="distinct Azure regions")
    entries(cli, work, "main.bicep", "param archive = { producerObjectId: 'invalid', secondaryLocation: 'westus2' }",
            expect_invalid="producer principal object ID")
