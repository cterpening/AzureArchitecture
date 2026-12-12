"""Build the same COBOL source, exercise three cases, and compare its stdout and return codes."""
import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent
DEFAULT_SOURCE = ROOT / "ledger.cob"
if not DEFAULT_SOURCE.is_file():
    DEFAULT_SOURCE = ROOT.parent.parent / "batch-processing-azure-batch/mainframe-batch/ledger.cob"
CASES = {
    "balanced": b"ACCT0001C000000725\nACCT0002D000000250\nACCT0003C000000100\n",
    "empty": b"",
    "invalid_direction": b"ACCT0001X000000725\n",
}


def command_lines(engine, work, source):
    if engine == "raincode":
        return [os.getenv("COBRC", "cobrc"), ":MaxMem=1G", source.name], None
    if engine != "gnucobol":
        raise ValueError("Unknown compiler.")
    return ["cobc", "-fixed", "-x", "-o", str(work/"ledger"), str(source)], [str(work/"ledger")]


def observe(engine, source_file):
    source_bytes = source_file.read_bytes().replace(b"\r\n", b"\n")
    with TemporaryDirectory() as directory:
        work = Path(directory)
        source = work/"ledger.cob"
        source.write_bytes(source_bytes)
        compile_args, run = command_lines(engine, work, source)
        subprocess.run(compile_args, cwd=work, check=True, timeout=300)
        if run is None:
            modules = [f for f in work.iterdir() if f.name.lower() == "ledger.dll"]
            if len(modules) != 1:
                raise RuntimeError("The Raincode compiler did not produce the ledger assembly.")
            run = [os.getenv("RCLRUN", "rclrun"), str(modules[0])]
        results = {}
        for name, payload in CASES.items():
            (work/"ledger.display").write_bytes(payload)
            response = subprocess.run(run, cwd=work, capture_output=True, timeout=60)
            results[name] = {"inputSha256": sha256(payload).hexdigest(), "returnCode": response.returncode,
                             "stdout": response.stdout.decode("utf-8").replace("\r\n", "\n")}
        return {"sourceSha256": sha256(source_bytes).hexdigest(), "cases": results}


def compare(expected, actual):
    if set(expected) != {"sourceSha256", "cases"} or expected != actual:
        mismatches = [key for key in CASES if expected.get("cases", {}).get(key) != actual["cases"][key]]
        raise ValueError("Source, input, stdout or exit code differs: " + ", ".join(mismatches))
    return {"matchedCases": len(actual["cases"]), "sourceSha256": actual["sourceSha256"]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["reference", "verify"])
    parser.add_argument("evidence", type=Path)
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--engine", choices=["gnucobol", "raincode"], required=True)
    args = parser.parse_args()
    output = observe(args.engine, args.source)
    if args.mode == "reference":
        with args.evidence.open("x", encoding="utf-8") as file:
            json.dump(output, file, indent=2)
    else:
        print(json.dumps(compare(json.loads(args.evidence.read_text()), output)))
