"""Use two local OCI registries and a disposable kind cluster to prove digest promotion and rollback."""
import argparse
from contextlib import ExitStack
import hashlib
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


def verify(cluster, kubeconfig, helm=None):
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
            run("docker", "run", "-d", "--name", container, "--network", "kind", "-p", "127.0.0.1::5000", REGISTRY)
            cleanup.callback(subprocess.run, ["docker", "rm", "-f", container], check=False)
            registries.append(container + ":5000")
        nonprod, production = registries
        work = Path(tmp)
        shutil.copytree(ROOT / "app", work / "app")
        skopeo = ["docker", "run", "--rm", "--network", "kind", "-v", f"{work}:/fixture", SKOPEO]
        helm_tool = [sys.executable, str(ROOT / "helm_release.py"), "--helm", helm] if helm else []
        deploy_name = "release-app-helm" if helm else "release-app"

        def package_chart(revision):
            artifacts = work / revision
            version = "0.1." + revision.removeprefix("v")
            run(*helm_tool, "package", "--artifacts", artifacts, "--revision", revision, "--version", version)
            # Publish to the first OCI registry, pull by its build version and compare the package bytes.
            registry = run("docker", "port", "registry-" + stage, "5000/tcp")
            run(helm, "push", artifacts / "release-chart.tgz", f"oci://{registry}/charts", "--plain-http")
            run(helm, "pull", f"oci://{registry}/charts/release-app", "--version", version, "--plain-http",
                "--destination", artifacts)
            archive = artifacts / f"release-app-{version}.tgz"
            assert hashlib.sha256(archive.read_bytes()).hexdigest() == (artifacts / "chart.sha256").read_text().strip()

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

        def deploy(env, registry, manifest, revision, timeout=120, release=None):
            for node in nodes:
                run("docker", "exec", node, "ctr", "-n", "k8s.io", "images", "pull", "--plain-http",
                    f"{registry}/release-app@{manifest}")
            installer = [*helm_tool, "deploy", "--artifacts", str(work / revision)] if helm else [sys.executable, str(ROOT / "release.py")]
            if release:
                installer.extend(["--release", release])
            return subprocess.run([*installer, "--kubeconfig", str(kubeconfig),
                                   "--namespace", env, "--image", f"{registry}/release-app@{manifest}",
                                   "--revision", revision, "--timeout", str(timeout)], check=False).returncode

        for rev in ["v1", "v2"]:
            manifest = build(rev)
            if helm:
                package_chart(rev)
            assert deploy(stage, nonprod, manifest, rev) == 0
            promote(rev, manifest)
            assert deploy(prod, production, manifest, rev) == 0
        bad = build("v3", broken=True)
        if helm:
            package_chart("v3")
        assert deploy(stage, nonprod, bad, "v3", 20) != 0
        events = json.loads(run(*kube, "-n", stage, "get", "events", "--field-selector", "reason=Unhealthy", "-o", "json"))
        assert any("Readiness probe failed" in e["message"] and "404" in e["message"] for e in events["items"])
        if helm:
            # The v2 service is ready and serves v2. A chart expecting v4 must fail its HTTP hook.
            package_chart("v4")
            assert deploy(stage, nonprod, manifest, "v4", 45) != 0
            failed_job = json.loads(run(*kube, "-n", stage, "get", "job/" + deploy_name + "-verify", "-o", "json"))
            assert failed_job["status"]["failed"] == 1
            assert deploy(stage, nonprod, manifest, "v4", 45, "preview-release") != 0
            assert not run(*kube, "-n", stage, "get", "deployment/preview-release", "service/preview-release",
                           "--ignore-not-found", "-o", "name")
            (work / "v2/chart.sha256").write_text("0" * 64)
            assert deploy(prod, production, manifest, "v2") != 0
        for env, registry in [(stage, nonprod), (prod, production)]:
            live = json.loads(run(*kube, "-n", env, "get", "deployment/" + deploy_name, "-o", "json"))
            assert live["spec"]["template"]["spec"]["containers"][0]["image"] == f"{registry}/release-app@{manifest}"
            assert run(*kube, "-n", env, "exec", "deployment/" + deploy_name, "--", "wget", "-qO-", "http://127.0.0.1:8080") == "v2"
        if helm:
            print("Verified identical OCI chart bytes, two Helm upgrades, HTTP hook rollback, initial install cleanup and altered artifact rejection.")
        print("v1 and v2 each built once, promoted by identical registry digest and served in both namespaces. v3 failed readiness; staging rolled back to v2.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--cluster", required=True)
    parser.add_argument("--kubeconfig", required=True, type=Path)
    parser.add_argument("--helm", help="Run the pipeline's packaged Helm release path with this Helm 3 executable")
    args = parser.parse_args()
    verify(args.cluster, args.kubeconfig, args.helm)
