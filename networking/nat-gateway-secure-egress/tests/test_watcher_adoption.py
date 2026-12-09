"""Verify a real saved watcher address plans a state-only forget using mocked providers."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
WATCHER = "azurerm_network_watcher.main"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--terraform", default="terraform")
    parser.add_argument("--plugin-dir", type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        scratch = Path(temp)
        for source in ROOT.glob("*.tf"):
            shutil.copy(source, scratch)
        previous = scratch / "previous"
        previous.mkdir()
        (previous / "main.tf").write_text("""
terraform {
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 3.0" }
  }
}
resource "azurerm_network_watcher" "main" {
  name                = "nw-example-dev-demo01"
  resource_group_name = "rg-nat-gateway-secure-egress-dev"
  location            = "eastus2"
}
""")
        # The apply exists only inside this disposable test and uses a mocked provider.
        (scratch / "adoption.tftest.hcl").write_text("""
mock_provider "azurerm" {}
mock_provider "random" {}
run "previous" {
  state_key = "existing-watcher"
  command   = apply
  module { source = "./previous" }
}
run "adopt" {
  state_key = "existing-watcher"
  command   = plan
  variables {
    project_name    = "example"
    resource_suffix = "demo01"
  }
}
""")
        init = [args.terraform, "init", "-backend=false", "-input=false", "-no-color"]
        if args.plugin_dir:
            init.append(f"-plugin-dir={args.plugin_dir.resolve()}")
        subprocess.run(init, cwd=scratch, check=True, stdout=subprocess.DEVNULL)
        tested = subprocess.run([args.terraform, "test", "-json", "-verbose"], cwd=scratch,
                                capture_output=True, text=True, check=False)
        events = [json.loads(line) for line in tested.stdout.splitlines()]
        if tested.returncode:
            errors = [event.get("diagnostic", {}) for event in events if event.get("type") == "diagnostic"]
            raise RuntimeError(f"Mocked watcher migration failed: {errors} {tested.stderr}")
        plan, = [event["test_plan"] for event in events if event.get("type") == "test_plan"]
        watcher, = [change for change in plan["resource_changes"] if change["address"] == WATCHER]
        assert watcher["change"]["actions"] == ["forget"], watcher["change"]["actions"]
        assert not any(change["type"] == "azurerm_network_watcher" and "create" in change["change"]["actions"]
                       for change in plan["resource_changes"])
    print("The old watcher is relinquished in state with no delete or replacement.")


if __name__ == "__main__":
    main()
