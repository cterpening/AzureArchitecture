"""Freeze two example model assets and render versioned registry and Kubernetes online endpoint definitions."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from statistics import linear_regression


SCHEMAS = "https://azuremlschemas.azureedge.net/latest/"
ENV_NAME = "power-score-runtime"
MODEL_NAME = "power-calibration"
CALIBRATIONS = {"1": [10, 60, 110, 160, 210], "2": [8, 60, 112, 164, 216]}


def dump(path, body):
    path.write_text(json.dumps(body, indent=2) + "\n", encoding="utf-8", newline="\n")


def build(folder, registry, image, endpoint, compute, instance_type):
    if not re.fullmatch(r".+@sha256:[a-f0-9]{64}", image):
        raise ValueError("Pin the scoring environment image by digest")
    folder.mkdir(parents=True, exist_ok=False)
    # The environment's immutable version is derived from its image; the same asset IDs go to all target environments.
    env_version = image.rsplit(":", 1)[-1]
    registry_uri = f"azureml://registries/{registry}"
    environment = {"$schema": SCHEMAS + "environment.schema.json", "name": ENV_NAME, "version": env_version,
                   "image": image, "inference_config": {k: {"port": 8080, "path": path} for k, path in
                          [("liveness_route", "/live"), ("readiness_route", "/ready"), ("scoring_route", "/score")]}}
    dump(folder / "environment.json", environment)
    dump(folder / "endpoint.json", {"$schema": SCHEMAS + "kubernetesOnlineEndpoint.schema.json", "name": endpoint,
         "auth_mode": "aml_token", "compute": "azureml:" + compute})
    for version, measurements in CALIBRATIONS.items():
        model_dir = folder / ("model-" + version)
        model_dir.mkdir()
        fit = linear_regression([0, 25, 50, 75, 100], measurements)
        model_file = model_dir / "model.json"
        dump(model_file, {"schema": 1, "version": version, "slope": fit.slope, "intercept": fit.intercept})
        digest = hashlib.sha256(model_file.read_bytes()).hexdigest()
        dump(folder / f"asset-{version}.json", {"$schema": SCHEMAS + "model.schema.json", "name": MODEL_NAME,
             "version": version, "type": "custom_model", "path": "./" + model_dir.name, "tags": {"sha256": digest}})
        slot = "blue" if version == "1" else "green"
        dump(folder / (slot + ".json"), {"$schema": SCHEMAS + "kubernetesOnlineDeployment.schema.json",
            "name": slot, "endpoint_name": endpoint, "model": f"{registry_uri}/models/{MODEL_NAME}/versions/{version}",
            "environment": f"{registry_uri}/environments/{ENV_NAME}/versions/{env_version}", "model_mount_path": "/models",
            "environment_variables": {"MODEL_ROOT": "/models", "MODEL_SHA256": digest},
            "instance_type": instance_type, "instance_count": 2, "readiness_probe": {"initial_delay": 2, "period": 5,
            "timeout": 2, "success_threshold": 1, "failure_threshold": 6}})
    dump(folder / "request.json", {"loadPercent": 50})


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--output", type=Path, required=True)
    for name in ("registry", "image", "endpoint", "compute", "instance-type"):
        cli.add_argument("--" + name, required=True)
    args = cli.parse_args()
    build(args.output, args.registry, args.image, args.endpoint, args.compute, args.instance_type)


if __name__ == "__main__":
    main()
