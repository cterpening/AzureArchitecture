"""Use real MLflow Tracking, registry alias updates and sklearn artifact loading."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import mlflow
from mlflow import MlflowClient
import pandas as pd

from model_workflow import evaluate, score, train, validated


class Lifecycle(unittest.TestCase):
    def test_bootstrap_challenger_regression_and_scoring(self):
        with tempfile.TemporaryDirectory() as scratch:
            subprocess.run([sys.executable, __file__, "--exercise", scratch], check=True)

    def exercise(self, scratch):
        uri = "sqlite:///" + str(Path(scratch, "tracking.sqlite")).replace("\\", "/")
        mlflow.set_tracking_uri(uri)
        mlflow.set_registry_uri(uri)
        client = MlflowClient()
        client.create_experiment("shipment-test", artifact_location=Path(scratch, "artifacts").as_uri())
        frame = pd.DataFrame([{
            "shipment_id": f"S-{n:03}", "split": "holdout" if n % 4 == 0 else "train",
            "distance_km": float(n), "units": float(n % 5 + 1), "minutes": 7.0 + n * 3 + (n % 5 + 1) * 4,
        } for n in range(1, 41)])
        params = {"model_name": "shipping-duration", "experiment": "shipment-test"}
        gate = {"max_mae": 80.0, "min_improvement": 1.0}
        versions = []
        for strategy in ("mean", "ridge", "mean"):
            version, run_id = train(frame, **params, source="demo.samples.shipments", version=11,
                                    strategy=strategy, alpha=1.0)
            self.assertEqual("11", client.get_run(run_id).data.params["delta_version"])
            versions.append(version)
            if strategy == "mean" and len(versions) == 1:
                rejection = evaluate(frame, **params, candidate=version, max_mae=0.01, min_improvement=1)
                self.assertFalse(rejection["promoted"])
                self.assertIsNone(rejection["selected_version"])
            result = evaluate(frame, **params, candidate=version, **gate)
            self.assertEqual(result["promoted"], len(versions) != 3)
        champion = client.get_model_version_by_alias("shipping-duration", "champion").version
        self.assertEqual(str(champion), versions[1])
        prediction = score(frame, "shipping-duration", result["selected_version"])
        self.assertTrue((prediction.model_version == versions[1]).all())
        self.assertEqual(len(prediction), len(frame))
        self.assertGreater(result["candidate_mae"], result["previous_mae"])
        self.assertTrue(evaluate(frame, **params, candidate=versions[1], **gate)["promoted"])
        with self.assertRaises(ValueError):
            validated(pd.concat([frame, frame.iloc[:1]]))
        print(f"Registered {versions}; retained {champion}; scored {len(prediction)} shipments.")


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--exercise":
        Lifecycle().exercise(sys.argv[2])
    else:
        unittest.main()
