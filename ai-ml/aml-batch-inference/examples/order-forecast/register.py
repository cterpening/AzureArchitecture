"""Register immutable per-entity and routed models from a completed Azure ML job."""
import argparse
import json
from pathlib import Path

from azure.ai.ml import MLClient
from azure.ai.ml.entities import Model
from azure.core.exceptions import ResourceNotFoundError
from azure.identity import AzureCliCredential

from forecast import assets, canonical


def register(client, job_name, directory):
    job = client.jobs.get(job_name)
    if job.status != "Completed":
        raise ValueError(f"Training job {job_name} is {job.status}.")
    bundle = json.loads((directory / "family" / "model.json").read_bytes())
    entries = list(assets(bundle))
    for name, version, folder, model in entries:
        if (directory / folder / "model.json").read_bytes() != canonical(model):
            raise ValueError(f"Downloaded artifact disagrees with the model bundle: {name}")
    for name, version, folder, _ in entries:
        path = f"azureml://jobs/{job_name}/outputs/models/paths/{folder}/"
        try:
            previous = client.models.get(name, version)
        except ResourceNotFoundError:
            # Register the named training output in the data store the compute identity can read.
            client.models.create_or_update(Model(name=name, version=version,
                                                 path=path, type="custom_model",
                                                 tags={"artifact_sha256": version, "training_output": path}))
        else:
            if not previous.tags or previous.tags.get("artifact_sha256") != version:
                raise ValueError(f"Registry has a conflicting version for {name}.")
    return bundle["version"]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ["subscription", "resource-group", "workspace", "job"]:
        p.add_argument("--" + name, required=True)
    args = p.parse_args()
    from tempfile import TemporaryDirectory
    with AzureCliCredential() as credential, TemporaryDirectory() as scratch:
        client = MLClient(credential, args.subscription, args.resource_group, args.workspace)
        client.jobs.download(name=args.job, output_name="models", download_path=scratch)
        matches = list(Path(scratch).rglob("family/model.json"))
        if len(matches) != 1:
            raise ValueError("Expected one named training output containing family/model.json.")
        print(register(client, args.job, matches[0].parents[1]))


if __name__ == "__main__":
    main()
