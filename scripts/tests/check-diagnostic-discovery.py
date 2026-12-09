"""Plan real diagnostic declarations against synthetic category responses with no Azure access."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
FIXTURES = Path(__file__).with_name("fixtures") / "diagnostic-categories"
CASES = {
    "security/azure-attestation": "Microsoft.Attestation/attestationProviders",
    "storage/azure-elastic-san": "Microsoft.ElasticSan/elasticSans",
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--terraform", default="terraform")
    parser.add_argument("--plugin-dir", type=Path, required=True, help="Offline Terraform provider mirror")
    args = parser.parse_args()
    mirror = args.plugin_dir.resolve(strict=True)
    for starter, resource_type in CASES.items():
        with tempfile.TemporaryDirectory() as temp:
            work = Path(temp)
            for source in (ROOT / starter).glob("*.tf"):
                shutil.copyfile(source, work / source.name)
            (work / "tests").mkdir()
            fixture = FIXTURES / (Path(starter).name + ".tftest.hcl")
            shutil.copyfile(fixture, work / "tests" / fixture.name)
            # Terraform defers data reads for a target being created, even if a mock supplies its ID.
            # Stand in for an already deployed resource for this lookup only. The diagnostic resource,
            # filtering expressions, count gates and workspace retain their checked-in configuration.
            resource_id = f"/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/{resource_type}/test"
            (work / "fixture_override.tf").write_text(
                'data "azurerm_monitor_diagnostic_categories" "workload" {\n'
                f'  resource_id = "{resource_id}"\n'
                '}\n', encoding="utf-8")
            subprocess.run([args.terraform, "init", "-input=false", "-backend=false", f"-plugin-dir={mirror}"],
                           cwd=work, check=True, stdout=subprocess.DEVNULL)
            print(starter, flush=True)
            subprocess.run([args.terraform, "test", "-no-color"], cwd=work, check=True)


if __name__ == "__main__":
    main()
