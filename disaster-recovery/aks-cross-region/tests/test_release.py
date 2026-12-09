"""Check failure and output contracts of the private DNS release gate without a cluster."""
import json
from pathlib import Path
import sys
import unittest
from unittest.mock import Mock

EXAMPLE = Path(__file__).resolve().parents[1] / "examples" / "blue-green"
sys.path.insert(0, str(EXAMPLE))
import release


class GateTests(unittest.TestCase):
    def setUp(self):
        self.route = json.loads((EXAMPLE / "route.example.json").read_text())
        self.target = self.route["green_target"]
        self.stable = self.route["record_name"] + "." + self.route["zone"]
        self.identity = {"slot": "green", "release": "v2"}

    def test_candidate_and_stable_names_on_same_target(self):
        calls = []
        def read(target, path, hostname):
            calls.append((target, path, hostname))
            return {"ready": True} if path == "/health" else self.identity
        output = release.proposal(self.route, "green", "v2", "terraform", read)
        self.assertEqual(output, {"release_dns": {**self.route, "active_slot": "green"}})
        self.assertEqual(calls, [(self.target, path, host) for host in (self.target, self.stable)
                                 for path in ("/health", "/release")])

    def test_unready_or_wrong_identity_blocks_each_name(self):
        for host in (self.target, self.stable):
            for path, invalid in (("/health", {"ready": 1}), ("/release", {"slot": "blue", "release": "v2"}),
                                  ("/release", {"slot": "green", "release": "v1"}), ("/release", [])):
                def read(target, requested, hostname):
                    if (hostname, requested) == (host, path):
                        return invalid
                    return {"ready": True} if requested == "/health" else self.identity
                with self.subTest(host=host, path=path, response=invalid), self.assertRaises(ValueError):
                    release.proposal(self.route, "green", "v2", "bicep", read)

    def test_rejects_invalid_route_before_connecting(self):
        reader = Mock()
        for field, invalid in (("blue_target", self.target), ("green_target", self.stable),
                               ("blue_target", "foo.test/path"), ("record_name", "@"), ("zone", "test")):
            with self.subTest(field=field), self.assertRaises(ValueError):
                release.proposal({**self.route, field: invalid}, "green", "v2", "terraform", reader)
        reader.assert_not_called()


if __name__ == "__main__":
    unittest.main()
