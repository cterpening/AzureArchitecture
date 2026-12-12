"""Check the live PromQL output expression and the workspace major for both supported SKUs."""
import argparse
import json
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT.parents[2] / "scripts" / "avm-bicep-batches"
sys.path.insert(0, str(TOOLS))
snapshot = runpy.run_path(str(TOOLS / "check.py"))["snapshot"]


def check(cli):
    with tempfile.TemporaryDirectory() as folder:
        arm = Path(folder) / "grafana.json"
        subprocess.run([cli, "build", str(ROOT / "main.bicep"), "--outfile", str(arm)], check=True)
        template = json.loads(arm.read_text(encoding="utf-8-sig"))
        output = template["outputs"]["prometheusQueryEndpoint"]["value"].lower()
        assert "microsoft.monitor/accounts" in output and output.endswith(".metrics.prometheusqueryendpoint]")
        for sku in ("Standard", "Essential"):
            state = snapshot(cli, arm, {"grafanaSku": sku}, sku)
            grafana, = [r for r in state["predictedResources"] if r["type"].lower() == "microsoft.dashboard/grafana"]
            assert grafana["properties"]["grafanaMajorVersion"] == "12" and grafana["sku"]["name"] == sku
        print("Both Bicep SKU selections request Grafana 12, and the output reads the service's PromQL endpoint.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    check(parser.parse_args().bicep)
