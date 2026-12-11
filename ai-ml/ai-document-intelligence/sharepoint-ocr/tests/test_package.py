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
from objects import DI, render_objects


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pac", nargs="+", default=["pac"], help="pac executable or dotnet <path-to-pac.dll>")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        site = "https://example.sharepoint.com/sites/quality"
        library = "00000000-0000-0000-0000-000000000017"
        objects = render_objects(site, library, "00000000-0000-0000-0000-000000000011",
                                 "https://fn-example.azurewebsites.net/api/match", "aao_MatchSecret", "normalized")
        for mode, definition in [("text", None), ("objects", objects)]:
            folder = root / mode
            folder.mkdir()
            original, rebuilt = folder / "input.zip", folder / "output.zip"
            pack(original, site, library, definition)
            for arguments in [["unpack", "--zipfile", original, "--folder", folder / "source"],
                              ["pack", "--folder", folder / "source", "--zipfile", rebuilt],
                              ["create-settings", "--solution-zip", rebuilt, "--settings-file", folder / "settings.json"]]:
                subprocess.run([*args.pac, "solution", *arguments], check=True)
            settings = json.loads((folder / "settings.json").read_text(encoding="utf-8-sig"))
            expected = {logical: api for api, logical in REFS.items()}
            if mode == "objects":
                expected["aao_documentread"] = DI
            assert {x["LogicalName"]: x["ConnectorId"].split("/")[-1] for x in settings["ConnectionReferences"]} == expected
            with ZipFile(original) as a, ZipFile(rebuilt) as b:
                assert json.loads(a.read(FILE)) == json.loads(b.read(FILE))
            print(mode, "round trip preserved the cloud flow and all connector references.")


if __name__ == "__main__":
    main()
