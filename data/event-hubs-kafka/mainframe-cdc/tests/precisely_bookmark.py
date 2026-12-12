import json
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from hashlib import sha256
from precisely.bookmark import compare, display, read_observation, restart

with TemporaryDirectory() as temp:
    identity = Path(temp)/"pilot.identity"
    identity.touch()
    args = SimpleNamespace(host="zos.example.test", publisher="PILOTPUB", port=2626, identity=identity,
                           subscriber="PILOTRPL", subscriber_pointer="/entries/0/subscriber", position_pointer="/entries/0/ack")
    fixture = {"entries": [{"subscriber": "PILOTRPL", "ack": "00F3A-9"}]}
    with patch("precisely.bookmark.subprocess.run") as run:
        run.return_value.stdout = json.dumps(fixture).encode()
        raw, position = display(args)
        assert json.loads(raw) == fixture and position == "00F3A-9"
        assert run.call_args.args[0] == ["sqdmon", "display", "//zos.example.test/PILOTPUB", "--tls", "--format=JSON",
                                         "--service=2626", "--identity=" + str(identity)]
    pattern = r"^Recovered subscriber=(?P<subscriber>[A-Z]+) last_ack=(?P<position>[A-F0-9-]+)$"
    log = b"Recovered subscriber=PILOTRPL last_ack=00F3A-9"
    assert restart(log, pattern) == ("PILOTRPL", position)
    shared = dict(scope="zos/PILOTPUB/g42", subscriber="PILOTRPL", sha256="a"*64)
    records = [dict(shared, phase="drained", selector=["publisher", "/ack"], position=position),
               dict(shared, phase="restart", selector=pattern, position=position),
               dict(shared, phase="advanced", selector=["publisher", "/ack"], position="01000-2")]
    assert compare(records)["advanced"] == "01000-2"
    evidence = Path(temp) / "restart"
    evidence.mkdir()
    (evidence / "native.bin").write_bytes(log)
    observed = dict(records[1], sha256=sha256(log).hexdigest())
    metadata = evidence / "observed.json"
    metadata.write_text(json.dumps(observed))
    assert read_observation(evidence) == observed
    metadata.write_text(json.dumps(dict(observed, position="MISMATCH")))
    try:
        read_observation(evidence)
    except ValueError:
        pass
    else:
        raise AssertionError("Decoded position differed from original native log")
    for i, updates in ((0, {"subscriber":"OTHER"}), (1, {"position":"001"}), (2, {"position":position}),
                       (2, {"selector":["other", "/ack"]}), (1, {"phase":"advanced"})):
        changed = list(records)
        changed[i] = dict(records[i], **updates)
        try:
            compare(changed)
        except ValueError:
            pass
        else:
            raise AssertionError("Invalid restart evidence passed")
    try:
        restart(log+b"\n"+log, pattern)
    except ValueError:
        pass
    else:
        raise AssertionError("Ambiguous native restart evidence passed")
print("SQDMON argument contract, opaque restart log extraction and five invalid bookmark cases passed using product fixtures.")
