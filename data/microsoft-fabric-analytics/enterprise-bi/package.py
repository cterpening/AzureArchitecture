"""Build Fabric REST create payloads for the semantic model and its bound Power BI report."""
import argparse
import base64
import json
from pathlib import Path
import re
from uuid import UUID

HERE = Path(__file__).resolve().parent


def package(name, definitions):
    parts = []
    for path, item in sorted(definitions.items()):
        encoded = json.dumps(item, ensure_ascii=False).encode()
        parts.append({"path":path, "payloadType":"InlineBase64", "payload":base64.b64encode(encoded).decode()})
    return {"displayName":name, "definition":{"parts":parts}}


def model_payload(endpoint, database):
    if (not re.fullmatch(r"[A-Za-z0-9-]+\.datawarehouse\.fabric\.microsoft\.com", endpoint) or
            not re.fullmatch(r"[A-Za-z][A-Za-z0-9_-]{1,63}", database)):
        raise ValueError("Supply the Fabric Warehouse SQL DNS name and warehouse item name.")
    root = HERE / "RetailMetrics.SemanticModel"
    bim = json.loads((root / "model.bim").read_text())
    bim["model"]["expressions"][0]["expression"] = f'Sql.Database("{endpoint}", "{database}")'
    return package("RetailMetrics", {"definition.pbism":json.loads((root/"definition.pbism").read_text()), "model.bim":bim})


def report_payload(model_id):
    model_id = str(UUID(model_id))
    root = HERE / "RetailOverview.Report"
    definitions = {file.relative_to(root).as_posix():json.loads(file.read_text())
                   for file in (root/"definition").rglob("*.json")}
    binding = json.loads((root/"definition.pbir").read_text())
    binding["datasetReference"] = {"byConnection":{"connectionString":"semanticmodelid="+model_id}}
    definitions["definition.pbir"] = binding
    return package("RetailOverview", definitions)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--output", required=True, type=Path)
    sub = cli.add_subparsers(dest="kind", required=True)
    model = sub.add_parser("model")
    model.add_argument("--endpoint", required=True)
    model.add_argument("--database", required=True)
    report = sub.add_parser("report")
    report.add_argument("--model-id", required=True)
    args = cli.parse_args()
    payload = model_payload(args.endpoint,args.database) if args.kind == "model" else report_payload(args.model_id)
    args.output.write_text(json.dumps(payload, indent=2), encoding="utf-8")
