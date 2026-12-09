"""Check the Azure ML SDK contracts without an Azure identity or subscription."""
from datetime import date
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest
from unittest.mock import MagicMock

from azure.ai.ml import load_job
from azure.core.exceptions import ResourceNotFoundError

from forecast import assets, canonical, fit, observations, publish
from register import register


HERE = Path(__file__).resolve().parent


class AzureTests(unittest.TestCase):
    def test_sdk_loads_both_command_jobs(self):
        for name in ("train", "score"):
            with self.subTest(name=name):
                job = load_job(HERE / (name + ".yml"))
                self.assertIn("python forecast.py " + name, job.command)
                self.assertIn("@sha256:", job.environment.image)
                self.assertEqual(job.identity.type, "managed_identity")
                self.assertEqual(job.compute, "cpu-batch-amlbatch")
                for output in job.outputs.values():
                    self.assertEqual(output.mode, "upload")
                    self.assertIn("azureml://datastores/orderresults/paths/${{name}}/", output.path)
                self.assertEqual(job.inputs["orders" if name == "train" else "requests"].mode, "download")

    def test_register_and_replay_versioned_models_and_reject_conflicts(self):
        bundle = fit(observations(HERE / "orders.csv"), date(2026, 1, 5))
        client, registry = MagicMock(), {}
        client.jobs.get.return_value = SimpleNamespace(status="Completed")

        def lookup(name, version):
            if (name, version) not in registry:
                raise ResourceNotFoundError("no model")
            return registry[name, version]

        def create(model):
            self.assertEqual(model.type, "custom_model")
            self.assertTrue(model.path.startswith("azureml://jobs/run1/outputs/models/paths/"))
            registry[model.name, model.version] = model

        client.models.get.side_effect = lookup
        client.models.create_or_update.side_effect = create
        with TemporaryDirectory() as tmp:
            folder = Path(tmp)
            for _, _, subdir, data in assets(bundle):
                publish(folder / subdir / "model.json", canonical(data))
            self.assertEqual(register(client, "run1", folder), bundle["version"])
            self.assertEqual(register(client, "run1", folder), bundle["version"])
            self.assertEqual(len(registry), 3)
            self.assertEqual(client.models.create_or_update.call_count, 3)
            registry["order-family", bundle["version"]].tags.clear()
            with self.assertRaisesRegex(ValueError, "conflicting version"):
                register(client, "run1", folder)
            next((folder / "entities").glob("*/model.json")).write_bytes(b"{}")
            with self.assertRaisesRegex(ValueError, "disagrees"):
                register(client, "run1", folder)

    def test_rejects_incomplete_training_job(self):
        client = MagicMock()
        client.jobs.get.return_value = SimpleNamespace(status="Failed")
        with self.assertRaisesRegex(ValueError, "Failed"):
            register(client, "run2", HERE)
        client.models.create_or_update.assert_not_called()


if __name__ == "__main__":
    unittest.main()
