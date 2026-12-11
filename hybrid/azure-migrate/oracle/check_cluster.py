"""Evaluate the Exadata cluster and network binding from the normal ARM entry point."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    binary = parser.parse_args().bicep
    profile = json.loads(
        (ROOT / "oracle/exadata.example.json").read_text(encoding="utf-8")
    )
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        subprocess.run(
            [
                binary,
                "build",
                str(ROOT / "bicep/main.bicep"),
                "--outfile",
                str(root / "entry.json"),
            ],
            check=True,
        )
        for name, settings in (
            ("disabled", None),
            ("cluster", profile),
            (
                "wrong-subnet",
                dict(
                    profile, subnetId=profile["subnetId"].replace("/vn-ora/", "/other/")
                ),
            ),
        ):
            params = root / "test.bicepparam"
            params.write_text(
                "using './entry.json'\n"
                + (
                    f"param exadataTarget = json('{json.dumps(settings)}')\n"
                    if settings
                    else ""
                ),
                encoding="utf-8",
            )
            cmd = [
                binary,
                "snapshot",
                str(params),
                "--mode",
                "overwrite",
                "--subscription-id",
                "00000000-0000-0000-0000-000000000001",
                "--location",
                "eastus",
                "--resource-group",
                "rg-ora",
            ]
            result = subprocess.run(cmd, capture_output=True, text=True)
            if name == "wrong-subnet":
                detail = (
                    result.stdout + result.stderr
                    if result.returncode
                    else params.with_suffix(".snapshot.json").read_text(
                        encoding="utf-8-sig"
                    )
                )
                assert "client subnet in the specified VNet" in detail, detail[:500]
                continue
            assert result.returncode == 0, result.stderr
            snap = json.loads(
                params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
            )
            assert not snap["diagnostics"], snap["diagnostics"]
            clusters = [
                r
                for r in snap["predictedResources"]
                if r["type"].lower() == "oracle.database/cloudvmclusters"
            ]
            assert len(clusters) == int(settings is not None)
            if settings:
                (target,) = clusters
                assert target["name"] == profile["name"]
                assert target["properties"] == {
                    k: v for k, v in profile.items() if k != "name"
                }
        print(
            "Passed baseline, entitled cluster binding and rejected unrelated subnet."
        )


if __name__ == "__main__":
    main()
