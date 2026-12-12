"""Exercise a real Trivy scan, two OCI registries and Kubernetes API-server admission on a disposable kind cluster."""
import argparse
from contextlib import ExitStack
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = "registry@sha256:6c5666b861f3505b116bb9aa9b25175e71210414bd010d92035ff64018f9457e"
SKOPEO = "quay.io/skopeo/stable@sha256:6bf19d1338db4333162b89ea3506e9a58d6bc5da7a0528cbbf3191d580626e0b"


def cmd(*args, data=None, failure=None):
    r = subprocess.run([str(x) for x in args], input=data, capture_output=True, text=True)
    if failure is not None:
        assert r.returncode and failure in r.stdout + r.stderr, (r.returncode, r.stdout, r.stderr)
    elif r.returncode:
        raise RuntimeError(f"{args[0]} {args[1]} failed: {r.stdout} {r.stderr}")
    return r.stdout.strip()


def main(args):
    kube = ["kubectl", "--kubeconfig", args.kubeconfig]
    context = cmd(*kube, "config", "current-context")
    if not context.startswith("kind-"):
        raise ValueError("Use a dedicated local kind cluster")
    for resource in ["namespace/artifact-trust", "namespace/secure-release", "validatingadmissionpolicy/scanned-image-digests",
                     "validatingadmissionpolicybinding/secure-release-images"]:
        assert not cmd(*kube, "get", resource, "--ignore-not-found", "-o", "name"), "Use a fresh fixture cluster"
    with tempfile.TemporaryDirectory() as tmp, ExitStack() as cleanup:
        work = Path(tmp)
        suffix = uuid.uuid4().hex[:8]
        hosts, names = [], []
        for stage in ("quarantine", "approved"):
            container = "scan-" + stage + "-" + suffix
            cmd("docker", "run", "-d", "--name", container, "--network", "kind", "-p", "127.0.0.1::5000", REGISTRY)
            cleanup.callback(subprocess.run, ["docker", "rm", "-f", container], check=False)
            hosts.append(cmd("docker", "port", container, "5000/tcp"))
            names.append(container)
        src, dst = [h + "/catalog" for h in hosts]
        base = work / "app"
        shutil.copytree(ROOT / "app", base)
        fixture = ROOT / "admission.yaml"
        cleanup.callback(subprocess.run, [*kube, "delete", "--ignore-not-found", "-f", fixture], check=False)
        cmd(*kube, "apply", "-f", fixture)
        trust = [*kube, "-n", "artifact-trust"]
        cmd(*trust, "create", "serviceaccount", "promoter")
        cmd(*trust, "create", "rolebinding", "fixture-promoter", "--role=approve-scanned-digest",
            "--serviceaccount=artifact-trust:promoter")
        restricted = json.loads(cmd(*kube, "config", "view", "--raw", "--minify", "-o", "json"))
        restricted["users"][0]["user"] = {"token": cmd(*trust, "create", "token", "promoter", "--duration=15m")}
        config = work / "promoter-config.json"
        config.write_text(json.dumps(restricted))
        assert cmd("kubectl", "--kubeconfig", config, "auth", "can-i", "patch", "configmap/approved-images", "-n", "artifact-trust") == "yes"
        cmd("kubectl", "--kubeconfig", config, "auth", "can-i", "patch", "validatingadmissionpolicy/scanned-image-digests", failure="no")
        cmd(*kube, "auth", "can-i", "patch", "configmap/approved-images", "-n", "artifact-trust",
            "--as=system:serviceaccount:secure-release:default", "--as-group=system:authenticated", failure="no")

        def build(tag):
            ref = src + ":" + tag
            cmd("docker", "build", "--platform", "linux/amd64", "--provenance=false", "-t", ref, base)
            cleanup.callback(subprocess.run, ["docker", "image", "rm", ref], check=False)
            cmd("docker", "save", "-o", work / "candidate.tar", ref)
            cmd("docker", "run", "--rm", "--network", "kind", "-v", f"{work / 'candidate.tar'}:/candidate.tar:ro", SKOPEO,
                "copy", "--dest-tls-verify=false", "docker-archive:/candidate.tar", f"docker://{names[0]}:5000/catalog:{tag}")
            descriptor = json.loads(cmd(args.oras, "manifest", "fetch", "--plain-http", "--descriptor", ref))
            return descriptor["digest"]

        def gate(digest, report, failure=None):
            cli = [sys.executable, ROOT / "scan-promote.py", "--trivy", args.trivy, "--oras", args.oras,
                   "--source", src, "--destination", dst, "--digest", digest, "--report", report,
                   "--kubeconfig", config, "--local-http"]
            if args.cache_dir:
                cli.extend(["--cache-dir", args.cache_dir])
            cmd(*cli, failure=failure)

        def pod(image, init=None, dry=True):
            spec = {"restartPolicy": "Never", "containers": [{"name": "app", "image": image, "imagePullPolicy": "IfNotPresent",
                    "readinessProbe": {"httpGet": {"path": "/", "port": 8080}, "periodSeconds": 2}}]}
            if init:
                spec["initContainers"] = [{"name": "prepare", "image": init}]
            obj = {"apiVersion": "v1", "kind": "Pod", "metadata": {"name": "catalog", "namespace": "secure-release"}, "spec": spec}
            return subprocess.run([*kube, "create", "-f", "-", *(["--dry-run=server"] if dry else [])],
                                  input=json.dumps(obj), capture_output=True, text=True)

        clean = build("candidate")
        cmd(args.oras, "manifest", "index", "create", "--plain-http", src + ":multi", "candidate")
        index = json.loads(cmd(args.oras, "manifest", "fetch", "--descriptor", "--plain-http", src + ":multi"))["digest"]
        gate(index, work / "index.json", "one concrete platform manifest")
        approved = dst + "@" + clean
        for _ in range(30):
            response = pod(approved)
            if response.returncode and "approved after scanning" in response.stderr:
                break
            time.sleep(1)
        else:
            raise AssertionError("The admission policy did not reject an unapproved digest: " + response.stderr)
        gate(clean, work / "clean.json")
        report = json.loads((work / "clean.json").read_text(encoding="utf-8-sig"))
        assert report["Metadata"]["OS"]["Family"] == "alpine" and report["Results"]
        assert pod(approved).returncode == 0
        for ref, init in [(dst + ":candidate", None), (src + "@" + clean, None), (approved, src + "@" + clean)]:
            denied = pod(ref, init)
            assert denied.returncode and "approved after scanning" in denied.stderr

        (base / "index.html").write_text("SYNTHETIC_RELEASE_BLOCK_ABCDEFGHIJKLMNOPQRST\n")
        blocked = build("rejected")
        gate(blocked, work / "blocked.json", "returned non-zero exit status 1")
        blocked_report = json.loads((work / "blocked.json").read_text(encoding="utf-8-sig"))
        assert any(s["RuleID"] == "repository-fixture-marker" for r in blocked_report["Results"] for s in r.get("Secrets", []))
        cmd(args.oras, "manifest", "fetch", "--descriptor", "--plain-http", dst + "@" + blocked, failure="not found")
        approvals = json.loads(cmd(*trust, "get", "configmap", "approved-images", "-o", "json"))["data"]
        assert list(approvals.values()) == [approved]
        assert "approved after scanning" in pod(dst + "@" + blocked).stderr

        for node in cmd(args.kind, "get", "nodes", "--name", context.removeprefix("kind-")).splitlines():
            internal = names[1] + ":5000/catalog@" + clean
            cmd("docker", "exec", node, "ctr", "-n", "k8s.io", "images", "pull", "--plain-http", internal)
            cmd("docker", "exec", node, "ctr", "-n", "k8s.io", "images", "tag", internal, approved)
        created = pod(approved, dry=False)
        assert created.returncode == 0, created.stderr
        cmd(*kube, "-n", "secure-release", "wait", "pod/catalog", "--for=condition=Ready", "--timeout=120s")
        debug = {"spec": {"ephemeralContainers": [{"name": "observe", "image": src + "@" + clean}]}}
        patch = work / "ephemeral.json"
        patch.write_text(json.dumps(debug))
        cmd(*kube, "-n", "secure-release", "patch", "pod/catalog", "--subresource=ephemeralcontainers", "--type=merge",
            "--patch-file", patch, "--dry-run=server", failure="approved after scanning")
        assert cmd(*kube, "-n", "secure-release", "exec", "catalog", "--", "wget", "-qO-", "http://127.0.0.1:8080") == "approved catalog service"
        print("Verified live vulnerability and secret scanning, denied index and flagged image, identical OCI digest, restricted approval privileges, init/ephemeral/container admission and HTTP from the admitted image.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--kubeconfig", type=Path, required=True)
    p.add_argument("--kind", default="kind")
    p.add_argument("--oras", default="oras")
    p.add_argument("--trivy", default="trivy")
    p.add_argument("--cache-dir", type=Path)
    main(p.parse_args())
