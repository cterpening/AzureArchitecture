import json
from pathlib import Path
import sys
import tempfile
import unittest


sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "avm-bicep-batches"))
from check import make_compute_snapshot_readable, resolve_cluster_sku, telemetry_wiring


class ExpressionTemplates(unittest.TestCase):
    def test_expression_properties_and_nested_templates_are_opaque_to_local_adapters(self):
        def deployment(properties):
            return {"type": "Microsoft.Resources/deployments", "properties": properties}

        expressions = [
            deployment("[variables('deploymentProperties')]"),
            deployment({"template": "[parameters('factoryTemplate')]"}),
            deployment({"template": {"resources": "[variables('resources')]"}}),
            deployment({"template": {"resources": []}, "parameters": "[variables('bindings')]"}),
        ]
        document = {"resources": {
            "unrelated": {"type": "Microsoft.DataFactory/factories/pipelines", "properties": "[variables('pipeline')]"},
            "parent": deployment({"template": {"resources": expressions}}),
            "unresolved": deployment({"template": "[parameters('template')]", "parameters": {
                "skuName": {"value": "Balanced_B3"}, "database": {"value": {"name": "default"}},
            }}),
        }}
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "compiled.json"
            path.write_text(json.dumps(document), encoding="utf-8")
            self.assertEqual(make_compute_snapshot_readable(path), path)
            self.assertEqual(resolve_cluster_sku(path), path)
            self.assertEqual(telemetry_wiring(document), 0)
            self.assertEqual(json.loads(path.read_text(encoding="utf-8")), document)

    def test_unresolved_telemetry_binding_fails_the_wiring_check(self):
        node = {"name": "module", "type": "Microsoft.Resources/deployments", "properties": {
            "template": {"parameters": {"enableTelemetry": {"type": "bool"}}, "resources": []},
            "parameters": "[variables('moduleParameters')]",
        }}
        with self.assertRaisesRegex(ValueError, "AVM telemetry switch is disconnected"):
            telemetry_wiring({"resources": [node]})
