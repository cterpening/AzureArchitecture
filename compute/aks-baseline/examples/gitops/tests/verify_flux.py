"""Exercise real Flux controllers on a disposable, explicitly selected kind cluster."""
import argparse
import base64
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import uuid

EXAMPLE = Path(__file__).resolve().parents[1]
STAGES = ("staging", "production")
GIT_SERVER = "alpine/git@sha256:4a0e72d49596a1f5d3701aeedafdadc5c0da4062be4657c7bdc4017387f591cc"


def run(*args, cwd=None, data=None):
    return subprocess.check_output([str(a) for a in args], input=data, cwd=cwd, text=True).strip()


def wait_for(read, expected, description, seconds=150):
    until = time.monotonic() + seconds
    actual = None
    while time.monotonic() < until:
        actual = read()
        if actual == expected:
            return
        time.sleep(2)
    raise AssertionError(f"{description}: expected {expected!r}, got {actual!r}")


def verify(cluster, kubeconfig):
    kube = ["kubectl", "--kubeconfig", str(kubeconfig)]
    if run(*kube, "config", "current-context") != "kind-" + cluster:
        raise ValueError("Specify a disposable kind cluster and its dedicated kubeconfig")
    for stage in STAGES:
        if run(*kube, "get", "ns", "delivery-" + stage, "--ignore-not-found", "-o", "name"):
            raise ValueError(f"Fixture namespace already exists: delivery-{stage}")
    for controller in ("source-controller", "kustomize-controller"):
        run(*kube, "-n", "flux-system", "rollout", "status", "deployment/" + controller, "--timeout=120s")

    created = []
    server_name = "flux-proof-" + uuid.uuid4().hex[:10]
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        source = directory / "source"
        bare = directory / "repo.git"
        keys = directory / "server"
        keys.mkdir()
        source.mkdir()
        shutil.copytree(EXAMPLE / "config", source / "config")
        git = ["git", "-C", str(source), "-c", "user.name=Fixture", "-c", "user.email=fixture@example.org"]
        run(*git, "init", "-b", "main", "--quiet")
        run(*git, "add", "config")
        run(*git, "commit", "--quiet", "-m", "Deploy 1.0.0")
        run("git", "clone", "--bare", "--quiet", source, bare)
        run(*git, "remote", "add", "fixture", bare)
        for key in (directory / "client", keys / "host"):
            run("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", key)
        shutil.copy(directory / "client.pub", keys / "client.pub")
        # Normalize tracked shell source for Windows checkouts before mounting it in Linux.
        (keys / "serve.sh").write_bytes((EXAMPLE / "tests/serve_git.sh").read_bytes().replace(b"\r\n", b"\n"))
        run("docker", "run", "-d", "--name", server_name, "--network", "kind", "--entrypoint", "sh",
            "-v", f"{keys}:/fixture-server:ro", "-v", f"{bare}:/repo.git:ro", GIT_SERVER, "/fixture-server/serve.sh")
        try:
            ip = run("docker", "inspect", "--format", "{{(index .NetworkSettings.Networks \"kind\").IPAddress}}", server_name)
            host_key = (keys / "host.pub").read_text().split()
            known = f"[{ip}]:2222 {host_key[0]} {host_key[1]}\n"

            def apply(obj):
                run(*kube, "apply", "--server-side", "-f", "-", data=json.dumps(obj))

            for stage in STAGES:
                ns = "delivery-" + stage
                run(*kube, "create", "namespace", ns)
                created.append(ns)
                run(*kube, "-n", ns, "create", "serviceaccount", "workloads")
                run(*kube, "-n", ns, "create", "rolebinding", "workloads", "--clusterrole=edit",
                    "--serviceaccount", ns + ":workloads")
                meta = {"name": "workload", "namespace": ns}
                secret = {"identity": (directory / "client").read_bytes(), "identity.pub": (directory / "client.pub").read_bytes(),
                          "known_hosts": known.encode()}
                apply({"apiVersion": "v1", "kind": "Secret", "metadata": meta,
                       "data": {k: base64.b64encode(v).decode() for k, v in secret.items()}})
                apply({"apiVersion": "source.toolkit.fluxcd.io/v1", "kind": "GitRepository", "metadata": meta,
                       "spec": {"url": f"ssh://root@{ip}:2222/repo.git", "interval": "10s", "ref": {"branch": "main"},
                                "secretRef": {"name": "workload"}}})
                apply({"apiVersion": "kustomize.toolkit.fluxcd.io/v1", "kind": "Kustomization", "metadata": meta,
                       "spec": {"interval": "10s", "retryInterval": "10s", "timeout": "90s", "prune": True,
                                "wait": True, "serviceAccountName": "workloads", "targetNamespace": ns,
                                "path": "./config/" + stage, "sourceRef": {"kind": "GitRepository", "name": "workload"}}})

            def check(stage, version):
                ns = "delivery-" + stage
                revision = "main@sha1:" + run(*git, "rev-parse", "HEAD")
                wait_for(lambda: run(*kube, "-n", ns, "get", "kustomization", "workload", "-o",
                                     "jsonpath={.status.lastAppliedRevision}"), revision, stage + " reconciled revision")
                run(*kube, "-n", ns, "rollout", "status", "deploy/release-page", "--timeout=90s")
                page = run(*kube, "-n", ns, "exec", "deploy/release-page", "--", "wget", "-qO-", "http://127.0.0.1:8080/index.html")
                if page != version:
                    raise AssertionError(f"{ns} served {page!r}, expected {version!r}")

            def promote(stage):
                (source / "config" / stage / "index.html").write_text("release-2.0.0\n")
                run(*git, "add", "config")
                run(*git, "commit", "--quiet", "-m", "Promote " + stage)
                run(*git, "push", "--quiet", "fixture", "main")

            for stage in STAGES:
                check(stage, "release-1.0.0")
            promote("staging")
            check("staging", "release-2.0.0")
            check("production", "release-1.0.0")
            promote("production")
            check("production", "release-2.0.0")
            run(*kube, "-n", "delivery-production", "scale", "deploy/release-page", "--replicas=2")
            wait_for(lambda: run(*kube, "-n", "delivery-production", "get", "deployment", "release-page",
                                 "-o", "jsonpath={.spec.replicas}"), "1", "Flux corrected drift")
            run(*git, "revert", "--no-edit", "HEAD")
            run(*git, "push", "--quiet", "fixture", "main")
            check("production", "release-1.0.0")
            check("staging", "release-2.0.0")
            print("Flux reconciled both namespaces, staged 2.0.0, promoted it, repaired replica drift and reverted production to 1.0.0.")
        finally:
            for ns in created:
                subprocess.run([*kube, "delete", "namespace", ns, "--wait=false"], check=False)
            subprocess.run(["docker", "rm", "-f", server_name], check=False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--cluster", required=True)
    parser.add_argument("--kubeconfig", required=True, type=Path)
    args = parser.parse_args()
    verify(args.cluster, args.kubeconfig)
