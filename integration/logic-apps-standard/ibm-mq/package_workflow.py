"""Build the deployment package for the dedicated Standard Logic App."""
import json
from pathlib import Path
import sys
from zipfile import ZIP_DEFLATED, ZipFile

WORKFLOW = Path(__file__).resolve().parent / "workflow"


def package(destination):
    files = sorted(WORKFLOW.rglob("*.json"))
    assert {file.relative_to(WORKFLOW).as_posix() for file in files} == {
        "host.json", "parameters.json", "mq-inbox/workflow.json"
    }
    parameters = json.loads((WORKFLOW / "parameters.json").read_text())
    definition = json.loads((WORKFLOW / "mq-inbox/workflow.json").read_text())["definition"]
    assert parameters.keys() == definition["parameters"].keys()
    for name, setting in parameters.items():
        assert setting["type"] == definition["parameters"][name]["type"] == "String"
        assert setting["value"].startswith("@appsetting('IBM_MQ_")
    with ZipFile(destination, "x", compression=ZIP_DEFLATED) as archive:
        for file in files:
            archive.write(file, file.relative_to(WORKFLOW).as_posix())


if __name__ == "__main__":
    package(sys.argv[1])
