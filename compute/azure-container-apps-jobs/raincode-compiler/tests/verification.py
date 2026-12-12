import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from pilot import CASES, DEFAULT_SOURCE, command_lines, compare, observe

result = observe("gnucobol", DEFAULT_SOURCE)
assert result["cases"]["balanced"]["stdout"] == "000000000002,000000000001,000000000000000825,000000000000000250\n"
assert result["cases"]["balanced"]["returnCode"] == result["cases"]["empty"]["returnCode"] == 0
assert result["cases"]["invalid_direction"]["returnCode"] == 8
assert compare(result, observe("gnucobol", DEFAULT_SOURCE))["matchedCases"] == 3
with TemporaryDirectory() as directory:
    cmd, run = command_lines("raincode", Path(directory), DEFAULT_SOURCE)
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
