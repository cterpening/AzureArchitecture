"""Use the starter's real RBAC configuration with two existing synthetic AKS clusters."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile


HERE = Path(__file__).resolve().parent


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--terraform", default="terraform")
    parser.add_argument("--plugin-dir", type=Path, required=True)
    args = parser.parse_args()
    mirror = args.plugin_dir.resolve(strict=True)
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        for source in HERE.parent.glob("*.tf"):
            shutil.copyfile(source, work / source.name)
        (work / "tests").mkdir()
        # Data reads for newly created AKS and ACR are deferred. Supply plan-known ARM IDs
        # only to the three GETs, leaving response selection and real role assignments intact.
        fixtures = HERE / "registry-fixtures"
        shutil.copyfile(fixtures / "lookup_override.tf.fixture", work / "lookup_override.tf")
        shutil.copyfile(fixtures / "roles.tftest.hcl.fixture", work / "tests/roles.tftest.hcl")
        subprocess.run([args.terraform, "init", "-input=false", "-backend=false", f"-plugin-dir={mirror}"],
                       cwd=work, check=True, stdout=subprocess.DEVNULL)
        subprocess.run([args.terraform, "test", "-no-color"], cwd=work, check=True)


if __name__ == "__main__":
    main()
