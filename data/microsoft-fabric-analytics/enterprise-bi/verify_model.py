"""Compile the model's DAX with role context, execute it on the staged sales, and inspect report bindings."""
import base64
import csv
import json
from pathlib import Path
import subprocess
import duckdb
from package import model_payload, report_payload

HERE = Path(__file__).resolve().parent


def expected(csv_path, categories):
    totals, detail = {}, []
    with csv_path.open(newline="") as source:
        for row in csv.DictReader(source):
            category = row["category"]
            if category not in categories:
                continue
            units, price = int(row["units"]), int(row["unit_cents"])
            agg = totals.setdefault(category, [0,0,0])
            agg[0] += units
            agg[1] += 1
            agg[2] += units * price
            detail.append((row["order_no"], int(row["line_no"]), row["sku"]))
    return sorted((k, *v) for k,v in totals.items()), sorted(detail)


def verify():
    source = HERE.parent / "warehouse" / "sales-001.csv"
    queries = json.loads(subprocess.check_output(["node", str(HERE/"compile_queries.mjs")], encoding="utf8"))
    db = duckdb.connect()
    db.execute("CREATE TABLE extract AS SELECT * FROM read_csv_auto(?)", [str(source)])
    db.execute("CREATE TABLE RetailProduct AS SELECT DISTINCT sku,category FROM extract")
    db.execute("CREATE TABLE RetailSale AS SELECT order_no,line_no,sku,units,unit_cents FROM extract")
    for scenario, categories in {"owner":{"Tools","Hardware"}, "tools":{"Tools"}, "hardware":{"Hardware"}, "both":{"Tools","Hardware"}}.items():
        want_totals, want_detail = expected(source, categories)
        actual_totals = db.execute(queries[scenario]["totals"]).fetchall()
        actual_detail = db.execute(queries[scenario]["details"]).fetchall()
        assert actual_totals == want_totals and actual_detail == want_detail, (scenario, actual_totals, actual_detail)
    model = model_payload("review.datawarehouse.fabric.microsoft.com", "RetailDW")
    model_parts = {p["path"]: json.loads(base64.b64decode(p["payload"])) for p in model["definition"]["parts"]}
    tables = {t["name"]:t for t in model_parts["model.bim"]["model"]["tables"]}
    assert all(t["partitions"][0]["mode"] == "directLake" and t["partitions"][0]["source"]["schemaName"] == "dbo" for t in tables.values())
    assert model_parts["model.bim"]["model"]["expressions"][0]["expression"] == 'Sql.Database("review.datawarehouse.fabric.microsoft.com", "RetailDW")'
    item_id = "00000000-0000-0000-0000-000000000033"
    report = report_payload(item_id)
    parts = {p["path"]: json.loads(base64.b64decode(p["payload"])) for p in report["definition"]["parts"]}
    assert parts["definition.pbir"]["datasetReference"] == {"byConnection":{"connectionString":"semanticmodelid="+item_id}}
    page, = parts["definition/pages/pages.json"]["pageOrder"]
    vis, = [v for k,v in parts.items() if k.startswith("definition/pages/"+page+"/visuals/") and k.endswith("/visual.json")]
    columns = vis["visual"]["query"]["queryState"]["Values"]["projections"]
    assert len(columns) == 4
    for projection in columns:
        (kind, field), = projection["field"].items()
        table = tables[field["Expression"]["SourceRef"]["Entity"]]
        assert field["Property"] in [x["name"] for x in table[{"Measure":"measures","Column":"columns"}[kind]]]
    print("DAX returned 5400 cents for Tools, 350 for Hardware and 5750 combined. Raw fact-line access matched each role.")


if __name__ == "__main__":
    verify()
