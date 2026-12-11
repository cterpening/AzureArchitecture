"""Create or update one managed Databricks job without starting it."""
import base64
from hashlib import sha256
import json
import os
from pathlib import Path
import subprocess
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import Request, urlopen


def register(call, job_name, cluster, run_as, config, notebook):
    if config["mode"] not in ("autoloader", "eventhubs"):
        raise ValueError("Set the deployed source to autoloader or eventhubs.")
    required = ["bronze", "silver", "gold", "checkpoints", "zones"]
    required += ["landing"] if config["mode"] == "autoloader" else ["rides_hub", "fares_hub", "namespace", "credential"]
    if any(not config.get(field) for field in required):
        raise ValueError("Missing a source, lookup, layer or checkpoint setting.")
    if config["mode"] == "eventhubs" and config["rides_hub"] == config["fares_hub"]:
        raise ValueError("Rides and fares need separate event hubs.")
    roots = [config[k].rstrip("/") for k in ("bronze", "silver", "gold", "checkpoints")]
    if len(set(roots)) != 4 or any(b.startswith(a + "/") for a in roots for b in roots if a != b):
        raise ValueError("Use separate, non-overlapping data and checkpoint paths.")
    target = config.get("cosmos")
    if target and any(not target.get(k) for k in ("endpoint", "database", "container", "credential")):
        raise ValueError("A Cosmos destination requires endpoint, database, container and service credential.")
    path, digest = publish_notebook(call, "taxi-stream", notebook)
    task = {"task_key": "taxi_stream", "existing_cluster_id": cluster,
            "notebook_task": {"notebook_path": path, "base_parameters": {"configuration": json.dumps(config)}},
            "max_retries": 1, "min_retry_interval_millis": 60000}
    if target:
        task["libraries"] = [{"pypi": {"package": "azure-cosmos==4.17.1"}}]
    return save_job(call, job_name, run_as, "azure-architecture-taxi-stream", digest, [task])


def publish_notebook(call, profile, notebook):
    digest = sha256(notebook.encode()).hexdigest()
    folder = "/Shared/azure-architecture/" + profile
    path = folder + "/" + digest
    call("POST", "/api/2.0/workspace/mkdirs", {"path": folder})
    call("POST", "/api/2.0/workspace/import", {"path": path, "format": "SOURCE", "language": "PYTHON",
         "overwrite": True, "content": base64.b64encode(notebook.encode()).decode()})
    return path, digest


def register_mlops(call, job_name, cluster, run_as, config, notebook):
    path, digest = publish_notebook(call, "shipment-mlops", notebook)
    tasks = []
    for stage, prior, inputs in (
        ("train", None, {}),
        ("evaluate", "train", {"candidate": "{{tasks.train.values.version}}"}),
        ("score", "evaluate", {"selected": "{{tasks.evaluate.values.selected}}", "job_run": "{{job.run_id}}"}),
    ):
        task = {"task_key": stage, "existing_cluster_id": cluster, "max_retries": 0,
                "notebook_task": {"notebook_path": path, "base_parameters": {
                    "configuration": json.dumps(config), "stage": stage, **inputs}}}
        if prior:
            task["depends_on"] = [{"task_key": prior}]
        tasks.append(task)
    return save_job(call, job_name, run_as, "azure-architecture-shipment-mlops", digest, tasks)


def save_job(call, job_name, run_as, tag, digest, tasks):
    settings = {"name": job_name, "max_concurrent_runs": 1, "tasks": tasks,
                "tags": {"managed_by": tag, "pipeline_sha": digest},
                "run_as": {"service_principal_name": run_as}}
    jobs = []
    args = {"name": job_name}
    while True:
        page = call("GET", "/api/2.2/jobs/list?" + urlencode(args))
        jobs.extend(j for j in page.get("jobs", []) if j["settings"]["name"] == job_name)
        if not page.get("next_page_token"):
            break
        args["page_token"] = page["next_page_token"]
    if len(jobs) > 1 or (jobs and jobs[0]["settings"].get("tags", {}).get("managed_by") != tag):
        raise ValueError("Job name collides with an unmanaged job or more than one job.")
    if jobs:
        job_id = jobs[0]["job_id"]
        call("POST", "/api/2.2/jobs/reset", {"job_id": job_id, "new_settings": settings})
    else:
        job_id = call("POST", "/api/2.2/jobs/create", settings)["job_id"]
    return {"jobId": job_id, "pipelineSha": digest}


def main():
    host = os.environ["WORKSPACE_HOST"]
    token = subprocess.check_output(["az", "account", "get-access-token", "--resource",
        "2ff814a6-3304-4ab8-85cb-cd0e6f879c1d", "--query", "accessToken", "-o", "tsv"], text=True).strip()
    def call(method, path, payload=None):
        request = Request("https://" + host + path, method=method, headers={
            "Authorization": "Bearer " + token, "Content-Type": "application/json"},
            data=json.dumps(payload).encode() if payload is not None else None)
        try:
            with urlopen(request, timeout=90) as response:
                return json.loads(response.read() or b"{}")
        except HTTPError as error:
            raise RuntimeError(f"Databricks {method} {path.split('?')[0]} returned {error.status}: "
                               + error.read().decode()[:500]) from error
    opts = json.loads(os.environ["JOB_SETTINGS"])
    publisher = register_mlops if os.environ.get("JOB_PROFILE") == "shipment-mlops" else register
    result = publisher(call, opts["name"], opts["clusterId"], opts["runAsApplicationId"], opts["configuration"],
                      os.environ["NOTEBOOK_SOURCE"])
    Path(os.environ["AZ_SCRIPTS_OUTPUT_PATH"]).write_text(json.dumps(result))


if __name__ == "__main__":
    main()
