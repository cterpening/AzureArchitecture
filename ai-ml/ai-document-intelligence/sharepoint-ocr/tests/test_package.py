"""Round-trip an unmanaged solution and check its flow and connection references with Power Platform CLI."""
import argparse
import json
from pathlib import Path
import subprocess
import sys
import tempfile
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from flow import REFS
from package import FILE, pack


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pac", nargs="+", default=["pac"], help="pac executable or dotnet <path-to-pac.dll>")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        original, rebuilt = root / "input.zip", root / "output.zip"
        pack(original, "https://example.sharepoint.com/sites/quality", "00000000-0000-0000-0000-000000000017")
        for arguments in [["unpack", "--zipfile", original, "--folder", root / "source"],
                          ["pack", "--folder", root / "source", "--zipfile", rebuilt],
                          ["create-settings", "--solution-zip", rebuilt, "--settings-file", root / "settings.json"]]:
            subprocess.run([*args.pac, "solution", *arguments], check=True)
        settings = json.loads((root / "settings.json").read_text(encoding="utf-8-sig"))
        assert {x["LogicalName"]: x["ConnectorId"].split("/")[-1] for x in settings["ConnectionReferences"]} == {
            logical: api for api, logical in REFS.items()}
        with ZipFile(original) as a, ZipFile(rebuilt) as b:
            assert json.loads(a.read(FILE)) == json.loads(b.read(FILE))
        print("Power Platform CLI preserved the cloud flow and resolved both connection references.")


if __name__ == "__main__":
    main()
