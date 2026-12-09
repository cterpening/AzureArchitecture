"""Apply a digest-pinned image and restore the previous healthy release if acceptance fails."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
IMAGE = re.compile(r"[a-z0-9][a-z0-9.:-]*/[a-z0-9][a-z0-9._/-]*@sha256:[0-9a-f]{64}")
STABLE_IMAGE = "delivery.azurearchitecture/healthy-image"
STABLE_RELEASE = "delivery.azurearchitecture/healthy-release"


def deploy(kubeconfig, namespace, image, revision, timeout):
    if not IMAGE.fullmatch(image) or not re.fullmatch(r"[0-9A-Za-z][0-9A-Za-z._-]{0,63}", revision):
        raise ValueError("Expected a registry image with a SHA-256 digest and a release identifier")
    kubectl = ["kubectl", "--kubeconfig", str(kubeconfig), "-n", namespace]

    def run(*args, data=None):
        return subprocess.check_output([*kubectl, *args], input=data, text=True).strip()

    def apply(target):
        manifest = json.loads((ROOT / "deploy.json").read_text())
        manifest["spec"]["template"]["spec"]["containers"][0]["image"] = target
        run("apply", "-f", "-", data=json.dumps(manifest))

    def accept(expected):
        run("rollout", "status", "deployment/release-app", f"--timeout={timeout}s")
        actual = run("exec", "deployment/release-app", "--", "wget", "-qO-", "http://127.0.0.1:8080/index.html")
        if actual != expected:
            raise RuntimeError(f"Expected release {expected!r}, got {actual!r}")

    existing = run("get", "deployment", "release-app", "--ignore-not-found", "-o", "json")
    service = run("get", "service", "release-app", "--ignore-not-found", "-o", "json")
    if service and json.loads(service)["metadata"].get("labels", {}).get("app.kubernetes.io/managed-by") != "azure-pipelines":
        raise ValueError("An existing release-app service belongs to another controller")
    annotations = {}
    if existing:
        metadata = json.loads(existing)["metadata"]
        if metadata.get("labels", {}).get("app.kubernetes.io/managed-by") != "azure-pipelines":
            raise ValueError("An existing release-app belongs to another controller")
        annotations = metadata.get("annotations", {})
    run("apply", "-f", str(ROOT / "service.yaml"))
    apply(image)
    try:
        accept(revision)
    except (RuntimeError, subprocess.CalledProcessError):
        if STABLE_IMAGE in annotations and STABLE_RELEASE in annotations:
            print("Acceptance failed. Restoring the last healthy image in " + namespace, file=sys.stderr)
            apply(annotations[STABLE_IMAGE])
            accept(annotations[STABLE_RELEASE])
        elif not existing:
            run("delete", "deployment", "release-app", "--wait=true")
            if not service:
                run("delete", "service", "release-app")
        raise
    run("annotate", "--overwrite", "deployment/release-app", f"{STABLE_IMAGE}={image}", f"{STABLE_RELEASE}={revision}")
    print(f"{namespace} is serving {revision} from {image}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--kubeconfig", required=True, type=Path)
    parser.add_argument("--namespace", required=True)
    parser.add_argument("--image", required=True)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--timeout", type=int, default=180)
    options = parser.parse_args()
    try:
        deploy(options.kubeconfig, options.namespace, options.image, options.revision, options.timeout)
    except (ValueError, RuntimeError, subprocess.CalledProcessError) as error:
        sys.exit(f"Release failed in {options.namespace}: {error}")
