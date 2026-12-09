import io
import json
from pathlib import Path
import runpy
import unittest


checker = runpy.run_path(str(Path(__file__).resolve().parents[1] / "check-avm-workload-plans.py"))


class WorkloadPlanTests(unittest.TestCase):
    def test_namespace_requires_original_authentication(self):
        resource = {
            "address": "module.namespace.azurerm_eventhub_namespace.this[0]",
            "mode": "managed",
            "type": "azurerm_eventhub_namespace",
            "change": {"after": {
                "sku": "Standard", "capacity": 1, "local_authentication_enabled": False,
                "public_network_access_enabled": True,
            }},
        }
        with self.assertRaisesRegex(ValueError, "configuration differs"):
            checker["check_workload"]({"resource_changes": [resource]}, "default_workload")

    def test_success_summary_requires_both_verbose_plans(self):
        stream = io.StringIO(json.dumps({
            "type": "test_summary", "test_summary": {"passed": 2, "failed": 0, "errored": 0},
        }))
        with self.assertRaisesRegex(ValueError, "Both native plan runs"):
            checker["main"](stream)


if __name__ == "__main__":
    unittest.main()
