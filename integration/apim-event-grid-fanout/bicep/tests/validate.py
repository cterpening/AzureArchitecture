"""Check the secure ARM contract and snapshot its subscription expressions with synthetic URLs."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


SUBSCRIPTION_TYPE = "Microsoft.EventGrid/topics/eventSubscriptions"
SAMPLE_URLS = {
    "handler1WebhookUrl": "https://first.invalid/test?slot=1",
    "handler2WebhookUrl": "https://second.invalid/test?slot=2",
}


def snapshot(cli, work, values):
    lines = ["using './fixture.json'"]
    lines.extend(f"param {key} = '{url}'" for key, url in values.items())
    params = work / "case.bicepparam"
    params.write_text("\n".join(lines) + "\n", encoding="utf-8")
    subprocess.run([
        cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
        "--resource-group", "rg-test", "--subscription-id", "00000000-0000-0000-0000-000000000001",
    ], check=True)
    return json.loads((work / "case.snapshot.json").read_text(encoding="utf-8-sig"))


def verify(cli, work):
    source = Path(__file__).resolve().parents[1] / "main.bicep"
    compiled = work / "compiled.json"
    subprocess.run([cli, "build", str(source), "--no-restore", "--outfile", str(compiled)], check=True)
    template = json.loads(compiled.read_text(encoding="utf-8-sig"))
    assert not template.get("outputs")
    for key in SAMPLE_URLS:
        parameter = template["parameters"][key]
        assert parameter["type"].lower() == "securestring" and parameter["defaultValue"] == ""

    # Snapshot deliberately leaves expressions involving secure parameters unevaluated.
    # Use plain strings only in this temporary copy with fixed, reserved .invalid hosts.
    for key in SAMPLE_URLS:
        template["parameters"][key]["type"] = "string"
    (work / "fixture.json").write_text(json.dumps(template), encoding="utf-8")
    for values in ({}, {"handler2WebhookUrl": SAMPLE_URLS["handler2WebhookUrl"]}, SAMPLE_URLS):
        result = snapshot(cli, work, values)
        assert not result["diagnostics"]
        resources = result["predictedResources"]
        subscriptions = {r["name"].split("/")[-1]: r for r in resources if r["type"] == SUBSCRIPTION_TYPE}
        expected = {
            f"sub-handler-{i}-dev": values[key]
            for i, key in enumerate(SAMPLE_URLS, start=1) if key in values
        }
        assert set(subscriptions) == set(expected)
        assert {r["type"] for r in resources if r["type"] != SUBSCRIPTION_TYPE} == {
            "Microsoft.ApiManagement/service", "Microsoft.EventGrid/topics",
        }
        for name, resource in subscriptions.items():
            properties = resource["properties"]
            assert properties["eventDeliverySchema"] == "EventGridSchema"
            assert properties["destination"] == {
                "endpointType": "WebHook", "properties": {"endpointUrl": expected[name]},
            }
            assert "/topics/egt-apim-eg-fanout-dev/eventSubscriptions/" in resource["id"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    with tempfile.TemporaryDirectory() as tmp:
        verify(parser.parse_args().bicep, Path(tmp))
    print("Bicep secure inputs and zero, one and two subscription cases passed.")
