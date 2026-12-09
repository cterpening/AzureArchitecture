"""Classical client for the Azure Quantum direct-integration example."""

import argparse
from collections import Counter
from hashlib import sha256
import json
import math
import sys
import time
from uuid import UUID, uuid4, uuid5

from azure.core.exceptions import AzureError, HttpResponseError, ResourceNotFoundError
from azure.identity import DefaultAzureCredential
from azure.quantum import Workspace
from qdk import TargetProfile, openqasm


TARGET = "ionq.simulator"
SCHEMA = "bell-parity-v1"
OUTCOMES = ("00", "01", "10", "11")
ACTIVE = {"Queued", "Waiting", "Executing", "Finishing", "CancellationRequested", "Cancelling"}
SUCCESS = {"Completed", "Succeeded"}
TERMINAL = SUCCESS | {"Failed", "Cancelled"}


class WorkflowError(Exception):
    pass


def circuit(parity):
    if parity not in ("even", "odd"):
        raise ValueError("Choose even or odd parity.")
    flip = "x q[1];" if parity == "odd" else ""
    return f"""OPENQASM 3.0;
include "stdgates.inc";
bit[2] c;
qubit[2] q;
h q[0];
cx q[0], q[1];
{flip}
c = measure q;
"""


def summary(histogram, parity):
    probabilities = dict.fromkeys(OUTCOMES, 0.0)
    if not isinstance(histogram, dict):
        raise WorkflowError("The result is missing the two-bit histogram.")
    seen = set()
    for display, weight in histogram.items():
        bits = display
        if isinstance(display, str) and display.startswith("["):
            try:
                values = json.loads(display)
            except ValueError:
                values = None
            if isinstance(values, list) and all(type(v) is int and v in (0, 1) for v in values):
                bits = "".join(map(str, values))
        if bits not in OUTCOMES or bits in seen or type(weight) not in (int, float) or not 0 <= weight <= 1:
            raise WorkflowError("Unexpected outcome or weight in the two-bit histogram.")
        probabilities[bits] = weight
        seen.add(bits)
    if not math.isclose(sum(probabilities.values()), 1, abs_tol=1e-6):
        raise WorkflowError("Result probabilities do not sum to one.")
    matches = ("00", "11") if parity == "even" else ("01", "10")
    return {"probabilities": probabilities, "expected_parity": parity,
            "parity_probability": sum(probabilities[bits] for bits in matches)}


def bounded_shots(value):
    count = int(value)
    if not 1 <= count <= 1000:
        raise ValueError("The starter accepts 1 to 1000 shots.")
    return count


def simulate(parity, shots):
    counts = Counter(openqasm.run(circuit(parity), shots=bounded_shots(shots), as_bitstring=True))
    return summary({key: count / shots for key, count in counts.items()}, parity)


def submission(workspace_id, request_id, parity, shots):
    metadata = {"workflow": SCHEMA, "parity": parity, "shots": str(bounded_shots(shots)),
                "source_sha256": sha256(circuit(parity).encode()).hexdigest()}
    identity = [workspace_id.rstrip("/").lower(), TARGET, metadata]
    return str(uuid5(request_id, json.dumps(identity, sort_keys=True))), metadata


def check_job(job, expected=None):
    details = job.details
    metadata = details.metadata
    if not isinstance(metadata, dict):
        raise WorkflowError("Job identity or circuit metadata did not match this workflow.")
    parity = metadata.get("parity")
    if (details.target != TARGET or metadata.get("workflow") != SCHEMA or parity not in ("even", "odd")
            or metadata.get("source_sha256") != sha256(circuit(parity).encode()).hexdigest()
            or details.input_data_format != "qir.v1" or details.output_data_format != "microsoft.quantum-results.v2"
            or str((details.input_params or {}).get("shots")) != metadata.get("shots")
            or (expected is not None and metadata != expected)):
        raise WorkflowError("Job identity or circuit metadata did not match this workflow.")
    return job


def submit(workspace, job_id, metadata):
    try:
        return check_job(workspace.get_job(job_id), metadata)
    except ResourceNotFoundError:
        pass
    target = workspace.get_targets(TARGET)
    if getattr(target, "name", None) != TARGET:
        raise WorkflowError("The IonQ simulator is unavailable in this workspace.")
    try:
        # A previous upload may have succeeded before a job was created.
        # Each attempt stages a new input blob but addresses the same Azure job.
        program = openqasm.compile(circuit(metadata["parity"]), target_profile=TargetProfile.Base)
        job = target.submit(program, name=SCHEMA,
                            shots=int(metadata["shots"]), job_id=job_id, metadata=metadata,
                            blob_name=f"input-{uuid4()}")
    except AzureError as exc:
        if isinstance(exc, HttpResponseError) and exc.status_code not in (408, 409, 429, 500, 502, 503, 504):
            raise
        try:
            return check_job(workspace.get_job(job_id), metadata)
        except ResourceNotFoundError:
            raise WorkflowError(f"Submission is unconfirmed. Retry the original inputs for job {job_id}.") from None
    return check_job(job, metadata)


def read(workspace, job_id, action, timeout):
    deadline = time.monotonic() + timeout
    while True:
        job = check_job(workspace.get_job(job_id))
        status = getattr(job.details.status, "value", job.details.status)
        if status not in ACTIVE | TERMINAL:
            raise WorkflowError(f"Job {job_id} returned an unknown status.")
        if action == "status":
            return {"job_id": job_id, "status": status}
        if status in SUCCESS:
            return {"job_id": job_id, "status": status,
                    **summary(job.get_results(), job.details.metadata["parity"])}
        if status in TERMINAL:
            raise WorkflowError(f"Job {job_id} ended with status {status}.")
        remaining = deadline - time.monotonic()
        if action == "result" or remaining <= 0:
            raise WorkflowError(f"Job {job_id} is {status}. Resume with wait or result.")
        time.sleep(min(remaining, 2))


def main(argv=None):
    cli = argparse.ArgumentParser(description=__doc__)
    commands = cli.add_subparsers(dest="command", required=True)
    for name in ("simulate", "submit", "status", "wait", "result"):
        command = commands.add_parser(name)
        if name in ("simulate", "submit"):
            command.add_argument("--shots", type=bounded_shots, default=100)
            command.add_argument("--parity", choices=("even", "odd"), default="even")
        if name != "simulate":
            command.add_argument("--workspace-id", required=True)
            command.add_argument("--location", required=True)
        if name == "submit":
            command.add_argument("--request-id", type=UUID, required=True)
        if name in ("status", "wait", "result"):
            command.add_argument("--job-id", type=UUID, required=True)
        if name == "wait":
            command.add_argument("--timeout", type=int, default=120)
    args = cli.parse_args(argv)
    try:
        if args.command == "simulate":
            result = simulate(args.parity, args.shots)
        else:
            if args.command == "submit":
                job_id, metadata = submission(args.workspace_id, args.request_id, args.parity, args.shots)
                print(f"Job ID {job_id}", file=sys.stderr, flush=True)
            with DefaultAzureCredential() as credential:
                workspace = Workspace(resource_id=args.workspace_id, location=args.location, credential=credential)
                if args.command == "submit":
                    job = submit(workspace, job_id, metadata)
                    result = {"job_id": job.id, "status": job.details.status}
                else:
                    timeout = getattr(args, "timeout", 0)
                    if timeout < 0:
                        raise WorkflowError("Use a nonnegative wait timeout.")
                    result = read(workspace, str(args.job_id), args.command, timeout)
        print(json.dumps(result, sort_keys=True))
        return 0
    except AzureError as exc:
        # SDK exceptions can include storage SAS URLs. Report only type and status.
        print(f"Azure request failed ({type(exc).__name__}, HTTP {getattr(exc, 'status_code', None)}).",
              file=sys.stderr)
    except (WorkflowError, ValueError) as exc:
        print(str(exc), file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
