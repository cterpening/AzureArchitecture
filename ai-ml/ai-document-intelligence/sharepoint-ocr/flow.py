"""Build a solution-aware Power Automate cloud flow for indexing OCR text on its original SharePoint item."""
from uuid import UUID
from urllib.parse import urlparse


SP = "shared_sharepointonline"
AI = "shared_commondataserviceforapps"
REFS = {SP: "aao_sharepoint", AI: "aao_aibuilder"}


def after(name, states=None):
    return {name: states or ["Succeeded"]} if name else {}


def connection(api, operation, parameters, dependency=None):
    return {"type": "OpenApiConnection", "runAfter": after(dependency), "inputs": {
        "host": {"connectionName": api, "operationId": operation, "apiId": "/providers/Microsoft.PowerApps/apis/" + api},
        "parameters": parameters, "authentication": "@parameters('$authentication')"}}


def render(site, library):
    parsed = urlparse(site)
    if parsed.scheme != "https" or not parsed.hostname or parsed.query or parsed.fragment or parsed.username:
        raise ValueError("Use the absolute HTTPS SharePoint site URL")
    library = str(UUID(library))
    data = {"dataset": site.rstrip("/"), "table": library}
    trigger = connection(SP, "GetOnNewFileItems", data)
    del trigger["runAfter"]
    trigger.update({"recurrence": {"frequency": "Minute", "interval": 3}, "splitOn": "@triggerOutputs()?['body/value']"})
    item = "_api/web/lists(guid'" + library + "')/items(@{triggerBody()?['ID']})"

    def http(method, uri, headers, name=None, body=None):
        params = {"dataset": site.rstrip("/"), "parameters/method": method, "parameters/uri": uri, "parameters/headers": headers}
        if body is not None:
            params["parameters/body"] = body
        return connection(SP, "HttpRequest", params, name)

    read = http("GET", item + "?$select=Id,OCRStatus,File/UIVersionLabel&$expand=File", {"Accept": "application/json;odata=verbose"})
    def metadata(status, text, reason):
        return {"type": "Compose", "inputs": {"OCRStatus": status, "OCRText": text, "OCRReviewReason": reason,
               "OCRSourceVersion": "@body('Read_item')?['d']?['File']?['UIVersionLabel']"}, "runAfter": {}}

    def save(compose):
        return http("POST", item, {"Accept": "application/json;odata=nometadata", "Content-Type": "application/json;odata=nometadata",
            "X-HTTP-Method": "MERGE", "IF-MATCH": "@body('Read_item')?['d']?['__metadata']?['etag']"}, compose,
            "@string(outputs('" + compose + "'))")

    get_file = connection(SP, "GetFileContent", {"dataset": site.rstrip("/"),
                          "id": "@triggerBody()?['{Identifier}']", "inferContentType": True})
    recognize = connection(AI, "aibuilderpredict_textrecognition",
        {"item/requestv2/base64Encoded": "@body('Get_file_content')"}, "Get_file_content")
    # This is the documented prebuilt OCR output. Iterate serially to preserve page and line order.
    pages = {"type": "Foreach", "foreach": "@coalesce(body('Recognize_text')?['responsev2']?['predictionOutput']?['results'], json('[]'))",
        "runtimeConfiguration": {"concurrency": {"repetitions": 1}}, "runAfter": after("Recognize_text"), "actions": {
        "Lines": {"type": "Foreach", "foreach": "@coalesce(items('Pages')?['lines'], json('[]'))",
            "runAfter": {}, "actions": {
            "Append_line": {"type": "AppendToStringVariable", "runAfter": {}, "inputs": {"name": "Recognized",
                "value": "@concat(coalesce(items('Lines')?['text'], ''), decodeUriComponent('%0A'))"}}}}}}
    recognize_scope = {"type": "Scope", "runAfter": {}, "actions": {
        "Get_file_content": get_file, "Recognize_text": recognize, "Pages": pages}}
    usable = {"type": "If", "runAfter": after("Recognize"), "expression": {"and": [
        {"greater": ["@length(trim(variables('Recognized')))", 0]},
        {"lessOrEquals": ["@length(trim(variables('Recognized')))", 60000]}]}, "actions": {
            "Index_metadata": metadata("Indexed", "@trim(variables('Recognized'))", ""),
            "Save_index": save("Index_metadata")}, "else": {"actions": {
            "Review_metadata": metadata("NeedsReview", "", "@if(empty(trim(variables('Recognized'))),'No readable text','Text exceeds metadata limit')"),
            "Save_review": save("Review_metadata")}}}
    retry_meta = metadata("Retry", "", "OCR service or file read failed. Inspect the run and resubmit.")
    retry_meta["runAfter"] = after("Recognize", ["Failed", "TimedOut"])
    fail = {"type": "Terminate", "runAfter": after("Save_retry"), "inputs": {"runStatus": "Failed",
            "runError": {"code": "RecognitionFailed", "message": "Check the connector and resubmit the run."}}}
    formats = {"type": "If", "runAfter": {}, "expression": {"or": [
        {"endsWith": ["@toLower(triggerBody()?['{FilenameWithExtension}'])", ext]} for ext in (".png", ".jpeg", ".jpg", ".pdf")]},
        "actions": {"Recognize": recognize_scope, "Use_text": usable, "Retry_metadata": retry_meta,
                    "Save_retry": save("Retry_metadata"), "Recognition_failed": fail},
        "else": {"actions": {"Unsupported_metadata": metadata("NeedsReview", "", "Unsupported file type"),
                             "Save_unsupported": save("Unsupported_metadata")}}}
    pending = {"type": "If", "runAfter": after("Start_text"),
        "expression": {"not": {"or": [{"equals": ["@body('Read_item')?['d']?['OCRStatus']", status]}
                                       for status in ["Indexed", "NeedsReview", "Reviewed"]]}},
        "actions": {"Supported_file": formats}, "else": {"actions": {}}}
    guard = {"type": "If", "runAfter": after("Read_item"),
        "expression": {"equals": ["@empty(body('Read_item')?['d']?['__metadata']?['etag'])", True]},
        "actions": {"Missing_etag": {"type": "Terminate", "runAfter": {}, "inputs": {"runStatus": "Failed",
                    "runError": {"code": "MissingETag", "message": "The SharePoint item version is missing."}}}}, "else": {"actions": {}}}
    start = {"type": "InitializeVariable", "runAfter": after("Check_version"),
             "inputs": {"variables": [{"name": "Recognized", "type": "string", "value": ""}]}}
    return {"schemaVersion": "1.0.0.0", "properties": {
        "connectionReferences": {api: {"runtimeSource": "embedded", "connection": {"connectionReferenceLogicalName": logical},
                                    "api": {"name": api}} for api, logical in REFS.items()},
        "definition": {"$schema": "https://schema.management.azure.com/providers/Microsoft.Logic/schemas/2016-06-01/workflowdefinition.json#",
            "contentVersion": "1.0.0.0", "parameters": {"$connections": {"type": "Object", "defaultValue": {}},
            "$authentication": {"type": "SecureObject", "defaultValue": {}}}, "triggers": {"File_created": trigger},
            "actions": {"Read_item": read, "Check_version": guard, "Start_text": start, "Process_pending": pending}}}}
