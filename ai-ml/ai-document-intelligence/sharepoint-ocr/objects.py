"""Extend the SharePoint intake flow with a trained detector, Document Intelligence Read and a polygon matcher."""
import re
from urllib.parse import urlparse
from uuid import UUID

from flow import AI, after, connection, render


DI = "shared_formrecognizer"


def render_objects(site, library, model, matcher_url, secret_name, units):
    uri = urlparse(matcher_url)
    if uri.scheme != "https" or not uri.hostname or uri.path != "/api/match" or uri.query or uri.fragment or uri.username:
        raise ValueError("Supply the HTTPS /api/match Function URL without credentials")
    if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{2,100}", secret_name) or units not in {"pixel", "normalized"}:
        raise ValueError("Supply a Power Platform secret environment-variable schema name and model coordinate units")
    flow = render(site, library)
    refs = flow["properties"]["connectionReferences"]
    refs[DI] = {"runtimeSource": "embedded", "connection": {"connectionReferenceLogicalName": "aao_documentread"},
                "api": {"name": DI}}
    top = flow["properties"]["definition"]["actions"]
    branch = top["Process_pending"]["actions"]["Supported_file"]
    # The trained AI Builder object-detection action accepts images; whole PDFs need page rasterization first.
    branch["expression"]["or"] = [expr for expr in branch["expression"]["or"] if expr["endsWith"][1] != ".pdf"]
    ops = branch["actions"]
    stages = ops["Recognize"]["actions"]
    file_action = stages["Get_file_content"]
    stages.clear()
    stages["Get_file_content"] = file_action
    stages["Detect_objects"] = connection(AI, "aibuilderpredict_objectdetection",
        {"recordId": str(UUID(model)), "item/requestv2/base64Encoded": "@body('Get_file_content')"}, "Get_file_content")
    stages["Read_document"] = connection(DI, "AnalyzeDocumentV40", {"api-version": "2024-11-30", "modelId": "prebuilt-read",
            "inputFileContent": "@body('Get_file_content')"}, "Get_file_content")
    stages["Get_matcher_key"] = connection(AI, "PerformUnboundAction", {"actionName": "RetrieveEnvironmentVariableSecretValue",
                                           "item/EnvironmentVariableName": secret_name}, "Get_file_content")
    secured = {"secureData": {"properties": ["inputs", "outputs"]}}
    stages["Get_matcher_key"]["runtimeConfiguration"] = secured
    stages["Match_objects"] = {"type": "Http", "runAfter": {k: ["Succeeded"] for k in ["Detect_objects", "Read_document", "Get_matcher_key"]},
        "runtimeConfiguration": secured, "inputs": {"method": "POST", "uri": matcher_url, "headers": {
        "Content-Type": "application/json", "x-functions-key": "@body('Get_matcher_key')?['EnvironmentVariableSecretValue']"},
        "body": {"detections": "@body('Detect_objects')", "ocr": "@body('Read_document')", "detectorUnit": units}}}
    text = "@body('Match_objects')?['text']"
    matches = "@string(body('Match_objects')?['matches'])"
    decision = ops["Use_text"]
    decision["expression"] = {"and": [{"equals": ["@body('Match_objects')?['reviewReason']", ""]},
        {"greater": ["@length(body('Match_objects')?['text'])", 0]},
        {"lessOrEquals": ["@length(body('Match_objects')?['text'])", 60000]},
        {"lessOrEquals": ["@length(string(body('Match_objects')?['matches']))", 60000]}]}
    decision["actions"]["Index_metadata"]["inputs"].update({"OCRText": text, "OCRMatches": matches})
    decision["else"]["actions"]["Review_metadata"]["inputs"].update({"OCRMatches": "",
        "OCRReviewReason": "@if(empty(body('Match_objects')?['reviewReason']),'Matched metadata exceeds column capacity',body('Match_objects')?['reviewReason'])"})
    ops["Retry_metadata"]["inputs"].update({"OCRMatches": "", "OCRReviewReason": "Detector, Document Intelligence, or Function failed. Inspect the run and resubmit."})
    branch["else"]["actions"]["Unsupported_metadata"]["inputs"].update({"OCRMatches": "", "OCRReviewReason": "Object detector requires a PNG or JPEG image"})
    # This mode uses the Function's scoped text directly.
    del top["Start_text"]
    top["Process_pending"]["runAfter"] = after("Check_version")
    return flow
