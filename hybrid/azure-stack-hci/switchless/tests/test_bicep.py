import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
CLI = "bicep"


def snapshot(count=None, mode=None, invalid=False):
    with tempfile.TemporaryDirectory() as stage:
        directory = Path(stage)
        for src in (ROOT / "bicep").glob("*.bicep"):
            shutil.copyfile(src, directory / src.name)
        text = "using './main.bicep'\nparam projectName = 'edge'\nparam resourceSuffix = 'fixture'\n"
        if count:
            profile = json.loads((ROOT / "switchless" / "tests" / f"profile-{count}.json").read_text())
            if invalid:
                profile["hostNetwork"]["enableStorageAutoIp"] = True
            (directory / "profile.json").write_text(json.dumps(profile), encoding="utf-8")
            text += "param switchless = {\n  profile: loadJsonContent('./profile.json')\n"
            if mode:
                text += "  mode: '" + mode + "'\n"
            text += "  siteData: { domainFqdn: 'site.example.invalid', infrastructureNetwork: [{ useDhcp: false, gateway: '10.8.0.1' }] }\n}\n"
        params = directory / "main.bicepparam"
        params.write_text(text, encoding="utf-8")
        proc = subprocess.run([CLI, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus", "--resource-group", "site"],
                              capture_output=True, text=True)
        if proc.returncode:
            raise ValueError(proc.stderr)
        report = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        if report["diagnostics"]:
            raise ValueError(report["diagnostics"])
        return [r for r in report["predictedResources"] if r["type"].endswith("/deploymentSettings")]


class Deployment(unittest.TestCase):
    def test_both_patterns(self):
        self.assertEqual(snapshot(), [])
        for count, mode in ((3, None), (4, "Deploy")):
            with self.subTest(count=count):
                row, = snapshot(count, mode)
                p = row["properties"]
                unit, = p["deploymentConfiguration"]["scaleUnits"]
                data = unit["deploymentData"]
                self.assertEqual(data["domainFqdn"], "site.example.invalid")
                self.assertEqual(p["deploymentMode"], mode or "Validate")
                self.assertEqual(len(set(p["arcNodeResourceIds"])), count)
                source = json.loads((ROOT / "switchless" / "tests" / f"profile-{count}.json").read_text())
                self.assertEqual(data["hostNetwork"], source["hostNetwork"])
                self.assertEqual(data["physicalNodes"], source["physicalNodes"])
        with self.assertRaisesRegex(ValueError, "physical site checker"):
            snapshot(3, invalid=True)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--bicep", default="bicep")
    CLI = p.parse_args().bicep
    unittest.main(argv=[__file__])
