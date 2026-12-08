"""Compile the Basic App Service Bicep starter and check its contract."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def require(predicate, message):
    if not predicate:
        raise AssertionError(message)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix="basic-web-bicep-") as directory:
        output = Path(directory) / "main.json"
        result = subprocess.run(
            [args.bicep, "build", str(root / "main.bicep"), "--no-restore", "--outfile", str(output)],
            capture_output=True, text=True,
        )
        require(result.returncode == 0 and "warning" not in result.stderr.casefold(),
                result.stderr or result.stdout or "Bicep build failed")
        template = json.loads(output.read_text(encoding="utf-8-sig"))
    definitions = template["parameters"]
    sample = json.loads((root / "parameters.example.json").read_text(encoding="utf-8-sig"))["parameters"]
    for name, expected in (("appServiceSku", "B1"), ("databaseSku", "S0"), ("enableStagingSlot", False), ("dotnetVersion", "10.0")):
        require(definitions[name]["defaultValue"] == expected, f"{name}: unexpected template default")
        require(sample.get(name, {"value": expected})["value"] == expected,
                f"{name}: sample disagrees with the expected default")

    resources = {resource["type"]: resource for resource in template["resources"]}
    app = resources["Microsoft.Web/sites"]
    slot = resources["Microsoft.Web/sites/slots"]
    for site in (app, slot):
        require(site["properties"]["siteConfig"]["linuxFxVersion"] == "[format('DOTNETCORE|{0}', parameters('dotnetVersion'))]",
                "Both deployment slots must follow the selected .NET runtime")
    require(app["properties"]["httpsOnly"] is True and slot["properties"]["httpsOnly"] is True,
            "App and staging slot must both be HTTPS-only")
    require(slot.get("condition") == "[parameters('enableStagingSlot')]",
            "The staging slot must be opt-in")
    require(template["outputs"]["stagingSlotUrl"]["value"].startswith("[if(parameters('enableStagingSlot'),"),
            "The staging URL must not read a slot that was not deployed")
    print("Basic App Service Bicep checks passed: defaults, HTTPS, and optional staging.")


if __name__ == "__main__":
    main()
