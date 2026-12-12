"""Edit one reserved ArcGIS Enterprise feature from an authorized ArcGIS Pro AVD session."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
from urllib.parse import urlencode, urlsplit
from urllib.request import build_opener, HTTPRedirectHandler, Request


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def post(url, data, referer):
    u = urlsplit(url)
    if u.scheme != "https" or not u.hostname or u.username or u.password or u.query or u.fragment:
        raise ValueError("Use an HTTPS ArcGIS Enterprise endpoint.")
    request = Request(url, data=urlencode({"f": "json", **data}).encode(),
                      headers={"Referer": referer} if referer else {}, method="POST")
    with build_opener(NoRedirect()).open(request, timeout=25) as response:
        result = json.load(response)
    if "error" in result:
        # ArcGIS error details can include request parameters. Retain the code only.
        raise ValueError(f"ArcGIS returned error {result['error'].get('code')}.")
    return result


def edit(portal, layer, token, oid, field, before, marker, transport=post):
    if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", field) or oid < 0 or not marker or marker == before:
        raise ValueError("Use a dedicated feature, editable text field and distinct nonempty marker.")
    portal, layer = portal.rstrip("/"), layer.rstrip("/")
    if not re.fullmatch(r"https://[^?#]+/FeatureServer/[0-9]+", layer, re.IGNORECASE):
        raise ValueError("Select a specific feature-service layer.")
    referer = token.get("referer", "")
    match = re.fullmatch(r"(https://[^?#]+?)/rest/services/.+/FeatureServer/[0-9]+", layer, re.IGNORECASE)
    if not match:
        raise ValueError("The layer URL must identify the registered server's REST services directory.")
    # The portal issues a server token only for a registered federation URL.
    exchange = transport(portal + "/sharing/rest/generateToken", {"token": token["token"], "serverUrl": match.group(1)}, referer)
    scoped = exchange["token"]

    def request(path, **params):
        return transport(layer + path, {"token": scoped, **params}, referer)

    metadata = request("")
    object_field = metadata["objectIdField"]
    detail = next((f for f in metadata["fields"] if f["name"] == field), None)
    if not detail or detail["type"] != "esriFieldTypeString" or not detail.get("editable") or len(marker) > detail.get("length", 0):
        raise ValueError("The selected field must be an editable text field long enough for the marker.")

    def feature():
        response = request("/query", objectIds=str(oid), outFields=object_field + "," + field, returnGeometry="true")
        rows = response["features"]
        if len(rows) != 1 or rows[0]["attributes"].get(object_field) != oid or not rows[0].get("geometry"):
            raise ValueError("The target must be exactly one existing geometry-bearing feature.")
        return rows[0]

    old = feature()
    if old["attributes"][field] not in (before, marker):
        raise ValueError("The feature value has changed since the operator's expected baseline.")
    if old["attributes"][field] != marker:
        update = {object_field: oid, field: marker}
        results = request("/applyEdits", updates=json.dumps([{"attributes": update}]), rollbackOnFailure="true")["updateResults"]
        if len(results) != 1 or not results[0].get("success") or results[0].get("objectId") != oid:
            raise ValueError("ArcGIS did not commit the selected feature edit.")
    new = feature()
    if new["attributes"][field] != marker or old["geometry"] != new["geometry"]:
        raise ValueError("The reread must return the saved marker with unchanged geometry.")
    digest = hashlib.sha256(json.dumps(new["geometry"], sort_keys=True, separators=(",", ":")).encode()).hexdigest()
    return {"layer": layer, "oid": oid, "field": field, "marker": marker, "geometry_sha256": digest}


def from_pro(project_path, map_name, layer_name, expected_portal, expected_layer, oid, field, before, marker):
    import arcpy
    portal = arcpy.GetActivePortalURL().rstrip("/")
    login = arcpy.GetSigninToken()
    install = arcpy.GetInstallInfo()
    if (portal.lower() != expected_portal.rstrip("/").lower() or not login or
            install["ProductName"] != "ArcGISPro" or arcpy.ProductInfo() not in
            ("ArcView", "ArcEditor", "ArcInfo", "Basic", "Standard", "Advanced")):
        raise ValueError("A licensed ArcGIS Pro session signed into the expected Enterprise portal is required.")
    project = arcpy.mp.ArcGISProject(project_path)
    maps = [m for m in project.listMaps() if m.name == map_name]
    layers = [l for m in maps for l in m.listLayers() if l.name == layer_name and l.isFeatureLayer and l.supports("DATASOURCE")]
    if len(maps) != 1 or len(layers) != 1:
        raise ValueError("The open ArcGIS project must reference the expected enterprise feature layer.")
    selected = layers[0]
    connections = selected.connectionProperties
    service = connections.get("connection_info", {}).get("url", "").rstrip("/")
    candidates = {selected.dataSource.rstrip("/").lower()}
    if service and str(connections.get("dataset", "")).isdigit():
        candidates.add(f"{service}/{connections['dataset']}".lower())
    if expected_layer.rstrip("/").lower() not in candidates:
        raise ValueError("The selected project layer resolves to another data source.")
    receipt = edit(portal, expected_layer, login, oid, field, before, marker)
    receipt.update(pro_version=install["Version"], project=project.filePath, map=map_name, session_host=os.environ.get("COMPUTERNAME"))
    return receipt


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    for arg in ("project", "map", "layer", "portal", "layer-url", "field", "marker"):
        p.add_argument("--" + arg, required=True)
    p.add_argument("--oid", type=int, required=True)
    p.add_argument("--expected", help="Current field value. Omit for a null field.")
    p.add_argument("--receipt", type=Path, required=True)
    a = p.parse_args()
    receipt = from_pro(a.project, a.map, a.layer, a.portal, a.layer_url, a.oid, a.field, a.expected, a.marker)
    a.receipt.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
