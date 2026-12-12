import json
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from pilot import CASES, DEFAULT_SOURCE, command_lines, compare, observe

result = observe("gnucobol", DEFAULT_SOURCE)
assert result["cases"]["balanced"]["stdout"] == "000000000002,000000000001,000000000000000825,000000000000000250\n"
assert result["cases"]["balanced"]["returnCode"] == result["cases"]["empty"]["returnCode"] == 0
assert result["cases"]["invalid_direction"]["returnCode"] == 8
with TemporaryDirectory() as directory:
    packaged = Path(directory)
    shutil.copyfile(ROOT / "pilot.py", packaged / "pilot.py")
    shutil.copyfile(DEFAULT_SOURCE, packaged / "ledger.cob")
    (packaged / "reference.json").write_text(json.dumps(result), encoding="utf-8")
    receipt = subprocess.check_output(
        [sys.executable, "pilot.py", "verify", "reference.json", "--engine", "gnucobol"],
        cwd=packaged, text=True,
    )
    assert json.loads(receipt) == {"matchedCases": 3, "sourceSha256": result["sourceSha256"]}
    cmd, run = command_lines("raincode", packaged, DEFAULT_SOURCE)
    assert cmd == ["cobrc", ":MaxMem=1G", "ledger.cob"] and run is None
changed = json.loads(json.dumps(result))
changed["cases"]["invalid_direction"]["returnCode"] = 0
try:
    compare(changed, result)
except ValueError:
    pass
else:
    raise AssertionError("Ignored an incorrect RETURN-CODE")
print("Real COBOL output and return codes 0/0/8 verified, including negative comparison.")
