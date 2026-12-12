"""Compile the stockroom template and check its scoped grants, service wiring and invalid profiles."""

import argparse
import json
from pathlib import Path
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[2] / "scripts/avm-bicep-batches"))
from check import build, snapshot


def verify(cli):
    inputs = json.loads((ROOT / "tests/infra.example.json").read_text())
    with tempfile.TemporaryDirectory() as temporary:
        template = Path(temporary) / "stock.json"
        arm = build(cli, ROOT / "bicep/main.bicep", template)
        (app,) = [
            r
            for r in arm["resources"]
            if r["type"].lower() == "microsoft.app/containerapps"
        ]
        env_expression = app["properties"]["template"]["containers"][0]["env"]
        assert "format('https://{0}-stockroom.internal.{1}'" in env_expression
        assert (
            "parameters('environmentName')" in env_expression
            and ".defaultDomain" in env_expression
        )
        plan = snapshot(cli, template, inputs, "stock")
        rows = plan["predictedResources"]
        apps = {
            r["name"]: r["properties"]
            for r in rows
            if r["type"].lower() == "microsoft.app/containerapps"
        }
        assert set(apps) == {"supply-workflow", "supply-stockroom"}
        for name, properties in apps.items():
            assert properties["configuration"]["ingress"]["external"] is False
            assert properties["configuration"]["ingress"]["allowInsecure"] is False
            (container,) = properties["template"]["containers"]
            env = {v["name"]: v["value"] for v in container["env"]}
            assert (
                container["image"] == inputs["image"]
                and container["probes"][0]["httpGet"]["path"] == "/health"
            )
            if name.endswith("workflow"):
                assert (
                    env["COSMOS_CONTAINER"] == "requests"
                    and env["AUDIENCE"] == inputs["workflowAudience"]
                )
                assert "STOCKROOM_URL" in env
                assert (
                    env["MODEL_BASE_URL"]
                    == "https://pilot-openai.openai.azure.com/openai/v1/"
                )
            else:
                assert (
                    env["COSMOS_CONTAINER"] == "orders"
                    and env["AUDIENCE"] == inputs["stockroomAudience"]
                )
                assert "COORDINATOR_PRINCIPAL_ID" in env and "MODEL_BASE_URL" not in env
        grants = [
            r["properties"]
            for r in rows
            if r["type"].lower().endswith("/sqlroleassignments")
        ]
        assert sorted(g["scope"].split("/dbs/")[1] for g in grants) == [
            "supply-pilot/colls/orders",
            "supply-pilot/colls/requests",
        ]
        access = [
            r
            for r in rows
            if r["type"].lower() == "microsoft.authorization/roleassignments"
        ]
        assert (
            len(access) == 3
            and sum("/registries/" in r["id"].lower() for r in access) == 2
        )
        for label, patch, expected in [
            (
                "tag",
                {"image": "pilotregistry.azurecr.io/stock:latest"},
                "SHA-256 image",
            ),
            ("hex", {"image": inputs["image"][:-1] + "z"}, "SHA-256 image"),
            (
                "audience",
                {"workflowAudience": inputs["stockroomAudience"]},
                "distinct Entra",
            ),
            ("subdomain", {"modelSubdomain": "elsewhere.example/"}, "custom subdomain"),
        ]:
            try:
                snapshot(cli, template, {**inputs, **patch}, label)
            except (ValueError, RuntimeError) as error:
                assert expected in str(error), error
            else:
                raise AssertionError(label + " was accepted")
    print("Five Bicep profiles passed for the coordinator and stockroom.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    verify(parser.parse_args().bicep)
