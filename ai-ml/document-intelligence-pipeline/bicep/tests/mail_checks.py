"""Assertions for the independent mail-processing module's evaluated ARM resources."""
from pathlib import Path
import json
import subprocess


def check_mail(cli, work, snapshot):
    template = json.loads(subprocess.check_output([cli, "build", str(work / "main.bicep"), "--stdout"]))
    resources = template["resources"]
    resources = resources.values() if isinstance(resources, dict) else resources
    deployment, = [r for r in resources if r["type"].lower() == "microsoft.resources/deployments"]
    assert "pdfMail" in deployment["condition"]
    assert deployment["dependsOn"], "Deploy the Document Intelligence account before wiring the worker."
    base = "param prefix = 'formsunittest'\nparam location = 'eastus2'\nparam analysisAccount = 'existing-test'\nparam tags = {}\n"
    for active in (False, True):
        params = base + "param settings = {connectionName: 'test-mail', trustedSender: 'sender@example.org'"
        params += ", startIntake: true, modelId: 'custom-test'}" if active else "}"
        result = snapshot(cli, work, params, "mail-forms.bicep")
        by_type = {r["type"]:r for r in result}
        lake = by_type["Microsoft.Storage/storageAccounts"]
        assert lake["properties"]["isHnsEnabled"] and not lake["properties"]["allowSharedKeyAccess"]
        assert {r["name"].split("/")[-1] for r in result if r["type"].endswith("blobServices/containers")} == {
            "pdf-inbox", "pdf-pages", "pdf-results"}
        app = by_type["Microsoft.Web/sites"]
        settings = {p["name"]:p["value"] for p in app["properties"]["siteConfig"]["appSettings"]}
        assert settings["DI_MODEL"] == ("custom-test" if active else "prebuilt-invoice")
        assert settings["AzureWebJobsStorage__accountName"] == lake["name"] and "AzureWebJobsStorage" not in settings
        assert app["properties"]["httpsOnly"] and app["identity"]["type"] == "SystemAssigned"
        assert by_type["Microsoft.DocumentDB/databaseAccounts"]["properties"]["disableLocalAuth"]
        index = by_type["Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers"]
        assert index["properties"]["resource"]["partitionKey"]["paths"] == ["/documentId"]
        writer = by_type["Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments"]["properties"]
        assert writer["scope"].endswith("/dbs/forms/colls/pages")
        assert writer["roleDefinitionId"].endswith("/00000000-0000-0000-0000-000000000002")
        intake = by_type["Microsoft.Logic/workflows"]
        props = intake["properties"]
        assert props["state"] == ("Enabled" if active else "Disabled")
        assert props["parameters"]["trustedSender"]["value"] == "sender@example.org"
        params = props["parameters"]["$connections"]["value"]["office365"]
        assert params["id"].endswith("/eastus2/managedApis/office365")
        assert params["connectionId"].endswith("/Microsoft.Web/connections/test-mail")
        definition = props["definition"]
        trigger = definition["triggers"]["Mailbox"]
        assert trigger["inputs"]["fetch"]["queries"]["includeAttachments"] is False
        assert trigger["conditions"] and "trustedSender" in trigger["conditions"][0]["expression"]
        actions = definition["actions"]["Attachments"]["actions"]["Pdf"]["actions"]
        assert actions["Store"]["inputs"]["authentication"]["audience"] == "https://storage.azure.com/"
        assert actions["Store"]["inputs"]["headers"]["x-ms-date"] == "@utcNow('r')"
        assert "pdf-inbox/" in actions["Store"]["inputs"]["uri"] and actions["Store"]["runAfter"] == {"Fetch":["Succeeded"]}
        grants = [r for r in result if r["type"] == "Microsoft.Authorization/roleAssignments"]
        assert len(grants) == 5
        mail, = [r for r in grants if "pdf-inbox/providers/" in r["id"]]
        assert intake["id"] in mail["properties"]["principalId"]
        assert mail["properties"]["roleDefinitionId"].endswith("ba92f5b4-2d11-453d-a403-e96b0029c9fe")
