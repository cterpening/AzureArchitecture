import io
import json
from pathlib import Path
import runpy
import unittest


checker = runpy.run_path(str(Path(__file__).resolve().parents[1] / "check-avm-workload-plans.py"))


class WorkloadPlanTests(unittest.TestCase):
    def test_hns_blob_service_requires_soft_delete_without_versioning(self):
        properties = {
            "isVersioningEnabled": False, "deleteRetentionPolicy": {"enabled": True, "days": 7},
            "containerDeleteRetentionPolicy": {"enabled": True, "days": 7},
        }
        change = {"address": "module.storage_main.module.blob_service.azapi_update_resource.this",
                  "mode": "managed", "type": "azapi_update_resource", "change": {"after": {
                      "type": "Microsoft.Storage/storageAccounts/blobServices@2025-06-01",
                      "body": {"properties": properties},
                  }}}
        plan = {"resource_changes": [change]}
        self.assertEqual(checker["check_workload"](plan, "default_workload"), 1)
        for key, invalid in (("isVersioningEnabled", True), ("deleteRetentionPolicy", {"enabled": False}),
                             ("containerDeleteRetentionPolicy", {"enabled": True, "days": 1})):
            with self.subTest(key=key):
                previous, properties[key] = properties[key], invalid
                with self.assertRaisesRegex(ValueError, "configuration differs"):
                    checker["check_workload"](plan, "default_workload")
                properties[key] = previous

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

    def test_optional_profiles_can_run_alongside_the_required_pair(self):
        change = {
            "mode": "managed", "address": "module.namespace.azurerm_eventhub_namespace.primary",
            "type": "azurerm_eventhub_namespace", "change": {"after": {
                "sku": "Standard", "capacity": 1, "local_authentication_enabled": True,
                "public_network_access_enabled": True,
            }},
        }
        messages = [
            {"type": "test_plan", "@testrun": name, "test_plan": {"resource_changes": [change]}}
            for name in ("default_workload", "monitoring_disabled")
        ]
        messages.append({"type": "test_plan", "@testrun": "optional_feature", "test_plan": {"resource_changes": []}})
        summary = {"type": "test_summary", "test_summary": {"passed": 3, "failed": 0, "errored": 0}}
        def stream():
            return io.StringIO("\n".join(json.dumps(msg) for msg in [*messages, summary]))
        checker["main"](stream())
        summary["test_summary"]["failed"] = 1
        with self.assertRaisesRegex(ValueError, "Both native plan runs"):
            checker["main"](stream())

    def test_success_summary_requires_both_verbose_plans(self):
        stream = io.StringIO(json.dumps({
            "type": "test_summary", "test_summary": {"passed": 2, "failed": 0, "errored": 0},
        }))
        with self.assertRaisesRegex(ValueError, "Both native plan runs"):
            checker["main"](stream)


if __name__ == "__main__":
    unittest.main()
