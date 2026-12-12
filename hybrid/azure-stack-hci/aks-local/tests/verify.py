"""Publish two images and reconcile them through Flux on a disposable kind cluster."""
import argparse
import base64
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import uuid

HERE = Path(__file__).resolve().parents[1]
BASELINE = HERE.parents[2] / "compute/aks-baseline/examples/gitops/tests"
sys.path.insert(0, str(BASELINE))
from verify_flux import GIT_SERVER, run, wait_for
sys.path.insert(0, str(HERE))
from release import write_release

REGISTRY = "registry@sha256:6c5666b861f3505b116bb9aa9b25175e71210414bd010d92035ff64018f9457e"
SKOPEO = "quay.io/skopeo/stable@sha256:6bf19d1338db4333162b89ea3506e9a58d6bc5da7a0528cbbf3191d580626e0b"
NAMESPACE = "edge-receipts"


def verify(cluster, kubeconfig):
    kube = ["kubectl", "--kubeconfig", str(kubeconfig)]
    if run(*kube, "config", "current-context") != "kind-" + cluster:
        raise ValueError("Use the dedicated kubeconfig of a disposable kind cluster")
    if run(*kube, "get", "namespace", NAMESPACE, "--ignore-not-found", "-o", "name"):
        raise ValueError("Fixture namespace already exists")
    for controller in ("source-controller", "kustomize-controller"):
        run(*kube, "-n", "flux-system", "rollout", "status", "deployment/" + controller, "--timeout=180s")
    ns = [*kube, "-n", NAMESPACE]
    unique = uuid.uuid4().hex[:10]
    registry, git_server = "edge-reg-" + unique, "edge-git-" + unique
    temp_tags = []
    nodes = run("kind", "get", "nodes", "--name", cluster).splitlines()

    def clean(*cmd):
        subprocess.run(cmd, check=False, capture_output=True)

    def ip(server):
        return run("docker", "inspect", "--format", '{{(index .NetworkSettings.Networks "kind").IPAddress}}', server)

    settings_dir = None
    with tempfile.TemporaryDirectory() as scratch:
        temp = Path(scratch)
        source, bare, keys = temp / "source", temp / "repo.git", temp / "keys"
        source.mkdir()
        keys.mkdir()
        git = ["git", "-C", str(source), "-c", "user.name=Fixture", "-c", "user.email=fixture@example.org"]
        try:
            run("docker", "run", "-d", "--name", registry, "--network", "kind", REGISTRY)
            cluster_registry = ip(registry) + ":5000"
            settings_dir = "/etc/containerd/certs.d/" + cluster_registry
            for node in nodes:
                run("docker", "exec", node, "mkdir", "-p", settings_dir)
                run("docker", "exec", "-i", node, "sh", "-c", 'cat > "$1/hosts.toml"', "sh", settings_dir,
                    data=f'server = "http://{cluster_registry}"\n[host."http://{cluster_registry}"]\ncapabilities = ["pull", "resolve"]\n')

            def publish(version):
                tag = "edge-receipts-" + unique + ":" + version
                temp_tags.append(tag)
                run("docker", "build", "--quiet", "--build-arg", "RELEASE=" + version, "-t", tag, HERE)
                run("docker", "save", "-o", temp / "image.tar", tag)
                skopeo = ["docker", "run", "--rm", "--network", "kind", "-v", f"{temp}:/fixture:ro", SKOPEO]
                repo = cluster_registry + "/edge-receipts"
                dest = "docker://" + repo + ":" + version
                run(*skopeo, "copy", "--dest-tls-verify=false", "docker-archive:/fixture/image.tar", dest)
                digest = run(*skopeo, "inspect", "--tls-verify=false", "--format", "{{.Digest}}", dest)
                return repo + "@" + digest

            first, second = publish("v1"), publish("v2")
            assert first != second
            write_release(source / "release", first)
            run(*git, "init", "-b", "main", "--quiet")
            run(*git, "add", "release")
            run(*git, "commit", "--quiet", "-m", "Deploy v1")
            run("git", "clone", "--bare", "--quiet", source, bare)
            run(*git, "remote", "add", "fixture", bare)
            for key in (temp / "client", keys / "host"):
                run("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", key)
            shutil.copy(temp / "client.pub", keys / "client.pub")
            (keys / "serve.sh").write_bytes((BASELINE / "serve_git.sh").read_bytes().replace(b"\r\n", b"\n"))
            run("docker", "run", "-d", "--name", git_server, "--network", "kind", "--entrypoint", "sh",
                "-v", f"{keys}:/fixture-server:ro", "-v", f"{bare}:/repo.git:ro", GIT_SERVER, "/fixture-server/serve.sh")
            address = ip(git_server)
            host_key = (keys / "host.pub").read_text().split()
            known = f"[{address}]:2222 {host_key[0]} {host_key[1]}\n".encode()
            run(*kube, "create", "namespace", NAMESPACE)
            run(*ns, "create", "serviceaccount", "delivery")
            run(*ns, "create", "rolebinding", "delivery", "--clusterrole=edit", "--serviceaccount", NAMESPACE + ":delivery")
            meta = {"name": "receipts", "namespace": NAMESPACE}
            for api, kind, spec in (
                ("v1", "Secret", {"data": {k: base64.b64encode(v).decode() for k, v in {
                    "identity": (temp / "client").read_bytes(), "identity.pub": (temp / "client.pub").read_bytes(),
                    "known_hosts": known}.items()}}),
                ("source.toolkit.fluxcd.io/v1", "GitRepository", {"spec": {
                    "url": f"ssh://root@{address}:2222/repo.git", "interval": "5s", "ref": {"branch": "main"},
                    "secretRef": {"name": "receipts"}}}),
                ("kustomize.toolkit.fluxcd.io/v1", "Kustomization", {"spec": {
                    "interval": "5s", "retryInterval": "5s", "timeout": "120s", "prune": True, "wait": True,
                    "serviceAccountName": "delivery", "targetNamespace": NAMESPACE, "path": "./release",
                    "sourceRef": {"kind": "GitRepository", "name": "receipts"}}}),
            ):
                run(*kube, "apply", "-f", "-", data=json.dumps({"apiVersion": api, "kind": kind, "metadata": meta, **spec}))

            def obj(kind, name):
                return json.loads(run(*ns, "get", kind, name, "-o", "json"))

            def call(path, body=None):
                script = ("import sys,urllib.request as u; p='http://127.0.0.1:8080'+sys.argv[1]; "
                          "r=u.Request(p, data=sys.argv[2].encode(), method='PUT') if len(sys.argv)>2 else p; "
                          "print(u.urlopen(r, timeout=5).read().decode())")
                return run(*ns, "exec", "edge-receipts-0", "--", "python", "-c", script, path, *([body] if body else []))

            def accepted(version, image):
                revision = "main@sha1:" + run(*git, "rev-parse", "HEAD")
                wait_for(lambda: obj("kustomization", "receipts").get("status", {}).get("lastAppliedRevision"),
                         revision, "Flux applied the approved revision", seconds=240)
                pod = obj("pod", "edge-receipts-0")
                assert pod["spec"]["containers"][0]["image"] == image and call("/release") == version
                node = json.loads(run(*kube, "get", "node", pod["spec"]["nodeName"], "-o", "json"))
                assert node["metadata"]["labels"].get("workload") == "edge"
                return pod["metadata"]["uid"]

            first_pod = accepted("v1", first)
            assert call("/receipts/job-17", "accepted") == "accepted"
            claim = obj("pvc", "receipts-edge-receipts-0")
            volume = claim["spec"]["volumeName"]
            assert claim["status"]["phase"] == "Bound" and volume
            write_release(source / "release", second)
            run(*git, "add", "release")
            run(*git, "commit", "--quiet", "-m", "Promote v2")
            run(*git, "push", "--quiet", "fixture", "main")
            second_pod = accepted("v2", second)
            assert second_pod != first_pod and call("/receipts/job-17") == "accepted"
            run(*git, "revert", "--no-edit", "HEAD")
            run(*git, "push", "--quiet", "fixture", "main")
            reverted = accepted("v1", first)
            assert reverted != second_pod and call("/receipts/job-17") == "accepted"
            assert obj("pvc", "receipts-edge-receipts-0")["spec"]["volumeName"] == volume
            print(json.dumps({"images": [first, second], "podReplacements": 2, "sameVolume": True,
                              "storageClass": claim["spec"]["storageClassName"], "restored": "v1",
                              "receipt": "accepted"}, indent=2))
        finally:
            clean(*kube, "delete", "namespace", NAMESPACE, "--ignore-not-found", "--wait=false")
            clean("docker", "rm", "-f", "-v", git_server, registry)
            if settings_dir:
                for node in nodes:
                    clean("docker", "exec", node, "rm", "-f", settings_dir + "/hosts.toml")
                    clean("docker", "exec", node, "rmdir", settings_dir)
            for tag in temp_tags:
                clean("docker", "image", "rm", tag)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--cluster", required=True)
    parser.add_argument("--kubeconfig", required=True, type=Path)
    args = parser.parse_args()
    verify(args.cluster, args.kubeconfig)
