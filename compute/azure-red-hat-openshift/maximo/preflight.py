"""Check a selected OpenShift release and bound RWO/RWX claims exported from the target cluster."""
import argparse
import json
from pathlib import Path
import re


def resource(path, api_version, kind):
    obj = json.loads(Path(path).read_text(encoding="utf-8-sig"))
    if not isinstance(obj, dict) or (obj.get("apiVersion"), obj.get("kind")) != (api_version, kind):
        raise ValueError(f"{path} must contain one {kind} object.")
    if obj["metadata"].get("deletionTimestamp"):
        raise ValueError(f"{kind} is being deleted.")
    return obj


def check_version(obj, expected):
    if not re.fullmatch(r"4\.[0-9]+\.[0-9]+", expected):
        raise ValueError("Use the full OpenShift 4.x.y patch selected for this deployment.")
    status = obj["status"]
    generation = obj["metadata"]["generation"]
    history = status["history"]
    if (obj["metadata"]["name"] != "version" or generation != status["observedGeneration"]
            or status["desired"]["version"] != expected or not history
            or (history[0]["state"], history[0]["version"]) != ("Completed", expected)):
        raise ValueError(f"The current observed cluster release must be a completed {expected} rollout.")
    conditions = {c["type"]: c["status"] for c in status["conditions"]}
    if (conditions.get("Available") != "True" or conditions.get("Progressing") != "False"
            or any(conditions.get(k, "False") != "False" for k in ("Failing", "Degraded"))):
        raise ValueError("ClusterVersion reports an unavailable, progressing or failing release.")


def check_claim(obj, namespace, expected_class, mode):
    spec, status = obj["spec"], obj["status"]
    modes = (spec.get("accessModes"), status.get("accessModes"))
    if (obj["metadata"]["namespace"] != namespace or spec.get("storageClassName") != expected_class
            or not spec.get("volumeName") or status.get("phase") != "Bound"
            or not all(isinstance(items, list) and mode in items for items in modes)):
        raise ValueError(f"Expected a bound {mode} claim in {namespace} using {expected_class}.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version-json", type=Path, required=True)
    parser.add_argument("--expected-openshift", required=True)
    parser.add_argument("--namespace", required=True)
    parser.add_argument("--rwo", nargs=2, metavar=("CLASS", "CLAIM_JSON"), required=True)
    parser.add_argument("--rwx", nargs=2, metavar=("CLASS", "CLAIM_JSON"), required=True)
    args = parser.parse_args()
    try:
        check_version(resource(args.version_json, "config.openshift.io/v1", "ClusterVersion"), args.expected_openshift)
        for (storage_class, path), mode in ((args.rwo, "ReadWriteOnce"), (args.rwx, "ReadWriteMany")):
            check_claim(resource(path, "v1", "PersistentVolumeClaim"), args.namespace, storage_class, mode)
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as error:
        parser.exit(1, f"Preflight failed: {error}\n")
    print(f"OpenShift {args.expected_openshift} reports a completed rollout. The selected RWO and RWX claims are bound.")


if __name__ == "__main__":
    main()
