"""Check a real signed-in Power BI viewer's aggregate and direct fact access against the sample input."""
import argparse
import csv
import json
from pathlib import Path
from uuid import UUID
import requests
from azure.identity import AzureCliCredential

HERE = Path(__file__).resolve().parent


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model-id", required=True, type=UUID)
    parser.add_argument("--category", required=True, choices=["Tools","Hardware"])
    args = parser.parse_args()
    queries = json.loads((HERE/"queries.json").read_text())
    token = AzureCliCredential().get_token("https://analysis.windows.net/powerbi/api/.default").token
    def run(query):
        response = requests.post(f"https://api.powerbi.com/v1.0/myorg/datasets/{args.model_id}/executeQueries",
                                 headers={"Authorization":"Bearer "+token}, json={"queries":[{"query":query}]},
                                 timeout=45, allow_redirects=False)
        response.raise_for_status()
        result, = response.json()["results"]
        if "error" in result:
            raise ValueError("DAX execution failed for this viewer.")
        table, = result["tables"]
        if "error" in table:
            raise ValueError("Power BI returned incomplete query results.")
        return table.get("rows", [])
    with (HERE.parent/"warehouse"/"sales-001.csv").open(newline="") as f:
        rows = [row for row in csv.DictReader(f) if row["category"] == args.category]
    expected = [{"Product[Category]":args.category,"[Units]":sum(int(r["units"]) for r in rows),"[Lines]":len(rows),
                 "[Cents]":sum(int(r["units"])*int(r["unit_cents"]) for r in rows)}]
    assert run(queries["totals"]) == expected, "Viewer sees unexpected totals or a second category"
    detail = [{"[Order]":r["order_no"],"[Line]":int(r["line_no"]),"[SKU]":r["sku"]} for r in rows]
    assert run(queries["details"]) == detail, "Direct Sales queries reveal or omit a fact row"
    print("Authenticated viewer sees only the selected category and its exact sales lines.")


if __name__ == "__main__":
    main()
