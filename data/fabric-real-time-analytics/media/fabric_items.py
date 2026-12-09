"""Build Fabric create-item bodies for an existing Eventhouse, database, and Event Hubs connection."""
import argparse
import base64
import json
from pathlib import Path
from urllib.parse import urlsplit
from uuid import UUID, uuid5, NAMESPACE_URL

HERE = Path(__file__).resolve().parent
GROUP = "media-qoe"


def key(name):
    return str(uuid5(NAMESPACE_URL, "urn:media-qoe:" + name))


def create_body(kind, name, path, definition):
    platform = {"$schema": "https://developer.microsoft.com/json-schemas/fabric/gitIntegration/platformProperties/2.0.0/schema.json",
                "metadata": {"type": kind, "displayName": name},
                "config": {"version": "2.0", "logicalId": key(name)}}
    def part(file, obj):
        payload = base64.b64encode(json.dumps(obj).encode()).decode()
        return {"path": file, "payload": payload, "payloadType": "InlineBase64"}
    return {"displayName": name, "type": kind, "definition": {
        "parts": [part(path, definition), part(".platform", platform)]}}


def render(workspace, house, database_id, connection, database, uri):
    workspace, house, database_id, connection = (str(UUID(x)) for x in (workspace, house, database_id, connection))
    endpoint = urlsplit(uri)
    if not database.strip() or endpoint.scheme != "https" or not endpoint.netloc or endpoint.path not in ("", "/"):
        raise ValueError("Supply the Eventhouse HTTPS query service URI and database name.")
    serial = {"type": "Json", "properties": {"encoding": "UTF8"}}
    graph = {"sources": [{"name": "PlayerHub", "type": "AzureEventHub", "properties": {
        "dataConnectionId": connection, "consumerGroupName": GROUP, "inputSerialization": serial}}],
        "streams": [{"name": "MediaQoE-stream", "type": "DefaultStream", "properties": {},
                     "inputNodes": [{"name": "PlayerHub"}]}], "operators": [],
        "destinations": [{"name": "RawSessions", "type": "Eventhouse", "inputNodes": [{"name": "MediaQoE-stream"}],
            "properties": {"dataIngestionMode": "ProcessedIngestion", "workspaceId": workspace,
                "itemId": house, "databaseName": database, "tableName": "MediaRaw", "inputSerialization": serial}}]}
    dashboard = {"$schema": "https://dataexplorer.azure.com/static/d/schema/74/dashboard.json",
        "id": key("dashboard"), "schema_version": 74, "title": "Media quality of experience",
        "autoRefresh": {"enabled": True, "defaultInterval": "1m", "minInterval": "1m"},
        "pages": [{"id": key("page"), "name": "Playback"}], "baseQueries": [], "parameters": [],
        "dataSources": [{"kind": "kusto-trident", "id": key("source"), "clusterUri": uri,
            "database": database, "databaseArtifactId": database_id, "workspace": workspace, "name": "Media"}],
        "queries": [], "tiles": []}
    queries = [("Regional playback", "table", {},
                "MediaQoE(ago(1h), now()) | order by Window desc, Region asc, Cdn asc"),
               ("Latest completed windows", "column", {"xColumn": "Window", "yColumns": ["AlertValue"],
                 "seriesColumns": ["Cohort"]}, (HERE / "activator.kql").read_text(encoding="utf-8"))]
    for n, (title, visual, options, query) in enumerate(queries):
        dashboard["tiles"].append({"id": key("tile" + title), "title": title, "visualType": visual,
            "pageId": key("page"), "layout": {"x": 0, "y": 6*n, "width": 12, "height": 6},
            "queryRef": {"kind": "query", "queryId": key(title)}, "visualOptions": options})
        dashboard["queries"].append({"id": key(title), "text": query, "usedVariables": [],
            "dataSource": {"kind": "inline", "dataSourceId": key("source")}})
    return {"eventstream": create_body("Eventstream", "MediaQoE", "eventstream.json", graph),
            "dashboard": create_body("KQLDashboard", "Media playback", "RealTimeDashboard.json", dashboard)}


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("workspace", "house", "database-id", "connection", "database", "uri"):
        p.add_argument("--" + name, required=True)
    p.add_argument("--output", required=True, type=Path)
    args = p.parse_args()
    items = render(args.workspace, args.house, args.database_id, args.connection, args.database, args.uri)
    args.output.mkdir(parents=True, exist_ok=False)
    for name, item in items.items():
        (args.output / (name + ".json")).write_text(json.dumps(item, indent=2), encoding="utf-8")
