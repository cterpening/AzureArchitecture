import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

SCRIPTS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SCRIPTS))
from diagnostic_category_inputs import category_inputs


def exports(provider="Microsoft.DevTestLab/labs"):
    parent = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/" + provider + "/lab"
    monitor = parent + "/providers/Microsoft.Insights/"
    categories = [{"id": monitor + "diagnosticSettingsCategories/" + name, "name": name, **props}
                  for name, props in [("Operations", {"categoryType": "Logs", "categoryGroups": ["allLogs"]}),
                                      ("AllMetrics", {"categoryType": "Metrics"})]]
    setting = {"id": monitor + "diagnosticSettings/existing", "workspaceId": "/private/workspace",
               "logs": [{"categoryGroup": "allLogs", "enabled": True}, {"category": "Ignored", "enabled": False}],
               "metrics": [{"category": "AllMetrics", "enabled": True}]}
    return categories, setting


class CategoryInputsTests(unittest.TestCase):
    def test_cli_exports_for_each_resource_and_no_identifiers_in_output(self):
        for kind in ("Microsoft.RedHatOpenShift/openShiftClusters", "Microsoft.DevTestLab/labs",
                     "Microsoft.LabServices/labs"):
            with self.subTest(kind=kind):
                result = category_inputs(*exports(kind))
                self.assertEqual(result, {"resource_diagnostic_categories": {
                    "log_categories": [], "log_groups": ["allLogs"], "metrics": ["AllMetrics"]}})

    def test_rest_shape_and_explicit_log_category(self):
        categories, setting = exports()
        wrapped = {"value": [{"id": r["id"], "name": r["name"], "properties": {
            k: v for k, v in r.items() if k not in ("id", "name")}} for r in categories]}
        result = category_inputs(wrapped, {"id": setting["id"], "properties": {
            "logs": [{"category": "Operations", "enabled": True}]}})
        self.assertEqual(result["resource_diagnostic_categories"]["log_categories"], ["Operations"])

    def test_refuses_unsupported_mixed_and_empty_selections(self):
        for logs in ([{"categoryGroup": "audit", "enabled": True}],
                     [{"category": "Operations", "enabled": True}, {"categoryGroup": "allLogs", "enabled": True}],
                     [{"category": "Operations", "enabled": "false"}], []):
            c, s = exports()
            s.update(logs=logs, metrics=[])
            with self.subTest(logs=logs), self.assertRaises(ValueError):
                category_inputs(c, s)

    def test_refuses_wrong_resource_and_partial_pages(self):
        c, s = exports()
        for invalid in ({"nextLink": "more", "value": c}, exports("Microsoft.LabServices/labs")[0], [{}]):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                category_inputs(invalid, s)

    def test_cli_failure_leaves_stdout_empty(self):
        with TemporaryDirectory() as tmp:
            categories, setting = exports()
            setting["logs"] = [{"category": "unsupported", "enabled": True}]
            paths = []
            for name, data in [("categories", categories), ("setting", setting)]:
                path = Path(tmp) / (name + ".json")
                path.write_text(json.dumps(data), encoding="utf-8-sig")
                paths.append(path)
            out = subprocess.run([sys.executable, SCRIPTS / "diagnostic_category_inputs.py", *paths],
                                 capture_output=True, text=True)
        self.assertNotEqual(out.returncode, 0)
        self.assertEqual(out.stdout, "")
        self.assertIn("absent", out.stderr)


if __name__ == "__main__":
    unittest.main()
