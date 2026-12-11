"""Exercise the Recovery Services vault soft-delete checks against mocked Terraform state."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile


REPO = Path(__file__).resolve().parents[1]
STATE_CASES = REPO / "scripts/tests/fixtures/recovery-vaults/vault-state.tftest.hcl"


def check(test, terraform, plugin_dir):
    root = test.parents[1]
    # Reuse the starter's mocked providers, deterministic vault IDs and required inputs.
    setup, separator, _ = test.read_text(encoding="utf-8").partition('\nrun "')
    if not separator or 'mock_provider "azurerm"' not in setup or 'mock_provider "azapi"' not in setup:
        raise ValueError(f"Cannot find mock setup in {test}")
    # Let the mock generate computed values once, when it creates the fixture vault.
    setup = setup.replace("override_during = plan", "override_during = apply")
    with tempfile.TemporaryDirectory(prefix="vault-state-") as directory:
        work = Path(directory)
        for source in root.glob("*.tf"):
            shutil.copy2(source, work / source.name)
        (work / "vault-state.tftest.hcl").write_text(
            setup + "\n" + STATE_CASES.read_text(encoding="utf-8"), encoding="utf-8"
        )
        init = [terraform, "init", "-input=false", "-backend=false", "-no-color"]
        if plugin_dir:
            init.append(f"-plugin-dir={plugin_dir}")
        subprocess.run(init, cwd=work, check=True, stdout=subprocess.DEVNULL)
        subprocess.run([terraform, "test", "-no-color"], cwd=work, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--terraform", default="terraform")
    parser.add_argument("--plugin-dir", type=Path, help="Optional filesystem provider mirror")
    args = parser.parse_args()
    cli = shutil.which(args.terraform)
    if not cli:
        parser.error("Terraform executable not found")
    tests = sorted(REPO.glob("*/*/terraform/tests/vault-protection.tftest.hcl"))
    if not tests:
        parser.error("No Recovery Services vault test suites found")
    for test in tests:
        print(test.parents[1].relative_to(REPO).as_posix(), flush=True)
        check(test, cli, args.plugin_dir.resolve() if args.plugin_dir else None)


if __name__ == "__main__":
    main()
