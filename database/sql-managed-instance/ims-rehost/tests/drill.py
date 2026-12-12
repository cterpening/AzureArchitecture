"""Compile and run the committed COBOL member through the relational DL/I fixture."""
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from compare import compare, events

EXPECTED = [
    ("INSERT-ROOT","OK","A001"), ("INSERT-ROOT","OK","B001"),
    ("INSERT-CHILD","OK","0001:00012.34"), ("INSERT-CHILD","OK","0002:-00005.25"),
    ("INSERT-CHILD","OK","0001:00099.00"), ("LOCATE-A","OK","A001"),
    ("NEXT-CHILD","OK","0001:00012.34"), ("NEXT-CHILD","OK","0002:-00005.25"), ("NEXT-CHILD","GE","-"),
    ("HOLD-SECOND","OK","0002:-00005.25"), ("REPLACE-SECOND","OK","0002:00007.75"),
    ("LOCATE-B","OK","B001"), ("NEXT-CHILD","OK","0001:00099.00"), ("LOCATE-A-AGAIN","OK","A001"),
    ("NEXT-CHILD","OK","0001:00012.34"), ("NEXT-CHILD","OK","0002:00007.75"), ("MISSING-ROOT","GE","-"),
]

with TemporaryDirectory() as directory:
    folder = Path(directory)
    subprocess.run(["gcc", "-shared", "-fPIC", str(ROOT/"tests/relay.c"), "-o", str(folder/"relay.so")], check=True)
    subprocess.run(["cobc", "-m", "-fstatic-call", "-fixed", "-o", str(folder/"IMSPILOT.so"), str(ROOT/"source/IMSPILOT.cbl")], check=True)
    output = subprocess.check_output([sys.executable, str(ROOT / "tests/local_ims.py"), directory], text=True)
    trace = "\n".join("RCIMS|" + "|".join(row) for row in EXPECTED)
    assert compare(trace, output) == 17
    try:
        compare(trace, output.replace("NEXT-CHILD|GE", "NEXT-CHILD|GB"))
    except ValueError:
        pass
    else:
        raise AssertionError("Ignored a differing PCB status.")
    print("Compiled COBOL verified 17 calls, raw EBCDIC and packed amounts, parent-scoped traversal, held update and missing segments.")
