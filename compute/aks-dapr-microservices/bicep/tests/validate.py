"""Check rendered registry and vault names for accepted Dapr deployment inputs."""
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main(bicep):
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        shutil.copy(ROOT / "main.bicep", root)
        def names(project, suffix=None):
            params = root / "names.bicepparam"
            text = f"using 'main.bicep'\nparam projectName = '{project}'\n"
            if suffix is not None:
                text += f"param resourceSuffix = '{suffix}'\n"
            params.write_text(text)
            subprocess.run([bicep, "snapshot", str(params), "--mode", "overwrite",
                            "--resource-group", "rg-test", "--subscription-id", "00000000-0000-4000-8000-000000000001",
                            "--tenant-id", "00000000-0000-4000-8000-000000000002"], check=True)
            plan = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not plan["diagnostics"], plan["diagnostics"]
            resources = {r["type"]: r["name"] for r in plan["predictedResources"]}
            registry = resources["Microsoft.ContainerRegistry/registries"]
            vault = resources["Microsoft.KeyVault/vaults"]
            assert re.fullmatch(r"[a-zA-Z0-9]{5,50}", registry), registry
            assert re.fullmatch(r"[a-zA-Z][a-zA-Z0-9-]{1,22}[a-zA-Z0-9]", vault), vault
            assert "--" not in vault
            return registry, vault

        assert names("mydapr", "a1b2c3") == ("crmydapra1b2c3", "kv-mydapr-a1b2c3")
        assert names("ab", "") == names("ab")
        assert names("commerceapi")[1] != names("commerceapp")[1]
    print("Five Dapr resource name snapshots passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
