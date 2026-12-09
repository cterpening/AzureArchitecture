"""Use two local OCI registries and a disposable kind cluster to prove digest promotion and rollback."""
import argparse
from contextlib import ExitStack
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import uuid

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = "registry@sha256:6c5666b861f3505b116bb9aa9b25175e71210414bd010d92035ff64018f9457e"
SKOPEO = "quay.io/skopeo/stable@sha256:6bf19d1338db4333162b89ea3506e9a58d6bc5da7a0528cbbf3191d580626e0b"


def run(*args, data=None):
    return subprocess.check_output([str(a) for a in args], input=data, text=True).strip()


def verify(cluster, kubeconfig):
    kube = ["kubectl", "--kubeconfig", kubeconfig]
    if run(*kube, "config", "current-context") != "kind-" + cluster:
        raise ValueError("Provide the dedicated kubeconfig of a disposable kind cluster")
    nodes = run("kind", "get", "nodes", "--name", cluster).splitlines()
    suffix = uuid.uuid4().hex[:8]
    with ExitStack() as cleanup, tempfile.TemporaryDirectory() as tmp:
        stage, prod = "stage-" + suffix, "prod-" + suffix
        registries = []
        for env in [stage, prod]:
            run(*kube, "create", "namespace", env)
            cleanup.callback(subprocess.run, [*kube, "delete", "namespace", env, "--wait=false"], check=False)
            container = "registry-" + env
            run("docker", "run", "-d", "--name", container, "--network", "kind", REGISTRY)
            cleanup.callback(subprocess.run, ["docker", "rm", "-f", container], check=False)
            registries.append(container + ":5000")
        nonprod, production = registries
        work = Path(tmp)
        shutil.copytree(ROOT / "app", work / "app")
        skopeo = ["docker", "run", "--rm", "--network", "kind", "-v", f"{work}:/fixture", SKOPEO]

        def digest(registry, tag):
            return run(*skopeo, "inspect", "--tls-verify=false", "--format", "{{.Digest}}",
                       f"docker://{registry}/release-app:{tag}")

        def build(revision, broken=False):
            if broken:
                with (work / "app/Dockerfile").open("a") as output:
                    output.write("\nUSER root\nRUN rm /usr/share/nginx/html/ready\nUSER 101\n")
            tag = f"{nonprod}/release-app:{revision}"
            run("docker", "build", "--provenance=false", "--build-arg", "RELEASE=" + revision,
                "-t", tag, work / "app")
            cleanup.callback(subprocess.run, ["docker", "image", "rm", tag], check=False)
            run("docker", "save", "-o", work / "image.tar", tag)
            run(*skopeo, "copy", "--dest-tls-verify=false", "docker-archive:/fixture/image.tar", "docker://" + tag)
            return digest(nonprod, revision)

        def promote(revision, manifest):
            run(*skopeo, "copy", "--preserve-digests", "--src-tls-verify=false", "--dest-tls-verify=false",
                f"docker://{nonprod}/release-app@{manifest}", f"docker://{production}/release-app:{revision}")
            assert digest(production, revision) == manifest

        def deploy(env, registry, manifest, revision, timeout=120):
            for node in nodes:
                run("docker", "exec", node, "ctr", "-n", "k8s.io", "images", "pull", "--plain-http",
                    f"{registry}/release-app@{manifest}")
            return subprocess.run([sys.executable, str(ROOT / "release.py"), "--kubeconfig", str(kubeconfig),
                                   "--namespace", env, "--image", f"{registry}/release-app@{manifest}",
                                   "--revision", revision, "--timeout", str(timeout)], check=False).returncode

        for rev in ["v1", "v2"]:
            manifest = build(rev)
            assert deploy(stage, nonprod, manifest, rev) == 0
            promote(rev, manifest)
            assert deploy(prod, production, manifest, rev) == 0
        bad = build("v3", broken=True)
        assert deploy(stage, nonprod, bad, "v3", 20) != 0
        events = json.loads(run(*kube, "-n", stage, "get", "events", "--field-selector", "reason=Unhealthy", "-o", "json"))
        assert any("Readiness probe failed" in e["message"] and "404" in e["message"] for e in events["items"])
        for env, registry in [(stage, nonprod), (prod, production)]:
            live = json.loads(run(*kube, "-n", env, "get", "deployment/release-app", "-o", "json"))
            assert live["spec"]["template"]["spec"]["containers"][0]["image"] == f"{registry}/release-app@{manifest}"
            assert run(*kube, "-n", env, "exec", "deployment/release-app", "--", "wget", "-qO-", "http://127.0.0.1:8080") == "v2"
        print("v1 and v2 each built once, promoted by identical registry digest and served in both namespaces. v3 failed readiness; staging rolled back to v2.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--cluster", required=True)
    parser.add_argument("--kubeconfig", required=True, type=Path)
    args = parser.parse_args()
    verify(args.cluster, args.kubeconfig)
