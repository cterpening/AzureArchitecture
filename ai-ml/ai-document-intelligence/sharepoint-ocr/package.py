"""Package an unmanaged Power Platform solution with a SharePoint trigger and the native AI Builder OCR action."""
import argparse
import json
from pathlib import Path
from xml.etree import ElementTree as ET
from zipfile import ZipFile, ZIP_DEFLATED

from flow import render


FLOW_ID = "6055869c-f54e-40e2-8b51-53c2d8a44e20"
NAME = "Index image text"
FILE = f"Workflows/IndexImageText-{FLOW_ID.upper()}.json"
VERSION = "1.0.0.0"


def child(parent, tag, value=None, **attributes):
    item = ET.SubElement(parent, tag, attributes)
    item.text = value
    return item


def labels(parent, group, tag, value):
    child(child(parent, group), tag, languagecode="1033", description=value)


def document():
    return ET.Element("ImportExportXml", version="9.2.0.0", SolutionPackageVersion="9.2",
                      languagecode="1033", generatedBy="Dataverse")


def manifest():
    root = document()
    s = child(root, "SolutionManifest")
    child(s, "UniqueName", "AAOImageText")
    labels(s, "LocalizedNames", "LocalizedName", "Index image text in SharePoint")
    labels(s, "Descriptions", "Description", "Extract searchable text and route unreadable files for review.")
    child(s, "Version", VERSION)
    child(s, "Managed", "0")
    publisher = child(s, "Publisher")
    child(publisher, "UniqueName", "AzureArchitectureExamples")
    labels(publisher, "LocalizedNames", "LocalizedName", "Azure Architecture Examples")
    labels(publisher, "Descriptions", "Description", "Repository examples.")
    child(publisher, "CustomizationPrefix", "aao")
    child(publisher, "CustomizationOptionValuePrefix", "75231")
    roots = child(s, "RootComponents")
    child(roots, "RootComponent", type="29", id="{" + FLOW_ID + "}", behavior="0")
    child(s, "MissingDependencies")
    return root


def customizations(references):
    root = document()
    child(root, "Entities")
    child(root, "Roles")
    flow = child(child(root, "Workflows"), "Workflow", WorkflowId="{" + FLOW_ID + "}", Name=NAME)
    for tag, value in {"JsonFileName": "/" + FILE, "Type": "1", "Subprocess": "0", "Category": "5", "Mode": "0",
            "Scope": "4", "OnDemand": "0", "TriggerOnCreate": "0", "TriggerOnDelete": "0", "AsyncAutodelete": "0",
            "SyncWorkflowLogOnFailure": "0", "StateCode": "0", "StatusCode": "1", "RunAs": "1", "IsTransacted": "1",
            "IntroducedVersion": VERSION, "IsCustomizable": "1", "IsCustomProcessingStepAllowedForOtherPublishers": "1",
            "PrimaryEntity": "none"}.items():
        child(flow, tag, value)
    labels(flow, "LocalizedNames", "LocalizedName", NAME)
    for tag in ["FieldSecurityProfiles", "Templates", "EntityMaps", "EntityRelationships", "OrganizationSettings",
                "optionsets", "CustomControls", "EntityDataProviders"]:
        child(root, tag)
    refs = child(root, "connectionreferences")
    for api, logical in references.items():
        ref = child(refs, "connectionreference", connectionreferencelogicalname=logical)
        child(ref, "connectionreferencedisplayname", "Image text " + logical)
        child(ref, "connectorid", "/providers/Microsoft.PowerApps/apis/" + api)
        child(ref, "iscustomizable", "1")
        child(ref, "statecode", "0")
        child(ref, "statuscode", "1")
    child(child(root, "Languages"), "Language", "1033")
    return root


def pack(path, site, library, definition=None):
    definition = definition or render(site, library)
    references = {val['api']['name']: val['connection']['connectionReferenceLogicalName']
                  for val in definition['properties']['connectionReferences'].values()}
    content = ET.Element("Types", xmlns="http://schemas.openxmlformats.org/package/2006/content-types")
    for ext in ["xml", "json"]:
        child(content, "Default", Extension=ext, ContentType="application/octet-stream")
    with ZipFile(path, "x", compression=ZIP_DEFLATED) as archive:
        for name, xml in [("[Content_Types].xml", content), ("solution.xml", manifest()), ("customizations.xml", customizations(references))]:
            archive.writestr(name, ET.tostring(xml, encoding="utf-8", xml_declaration=True))
        archive.writestr(FILE, json.dumps(definition, indent=2).encode())


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--site", required=True)
    cli.add_argument("--library", required=True, help="SharePoint document library list GUID")
    cli.add_argument("--output", required=True, type=Path)
    cli.add_argument("--object-model", help="Published AI Builder detection model GUID")
    cli.add_argument("--matcher-url", help="Deployed Azure Function /api/match URL")
    cli.add_argument("--key-variable", help="Schema name of the Key Vault-backed Power Platform secret variable")
    cli.add_argument("--detector-units", choices=["normalized", "pixel"])
    args = cli.parse_args()
    options = [args.object_model, args.matcher_url, args.key_variable, args.detector_units]
    definition = None
    if any(options):
        if not all(options):
            cli.error("Object mode requires --object-model, --matcher-url, --key-variable and --detector-units")
        from objects import render_objects
        definition = render_objects(args.site, args.library, *options)
    pack(args.output, args.site, args.library, definition)
