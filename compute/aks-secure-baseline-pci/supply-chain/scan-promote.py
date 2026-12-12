"""Scan the quarantined manifest, copy it intact, then authorize the exact destination image in AKS."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile


def run(*cmd):
    return subprocess.check_output([str(x) for x in cmd], text=True).strip()


def main(args):
    if not re.fullmatch(r"sha256:[a-f0-9]{64}", args.digest):
        raise ValueError("Expected the OCI manifest digest produced by the build")
    for value in (args.source, args.destination):
        if not re.fullmatch(r"[a-z0-9.-]+(?::[0-9]+)?/[a-z0-9._/-]+", value):
            raise ValueError("Supply separate registry/repository references without tags or digests")
    if args.source.split("/")[0] == args.destination.split("/")[0]:
        raise ValueError("Build and approved registry boundaries must be separate")
    plain = ["--plain-http"] if args.local_http else []
    source = args.source + "@" + args.digest
    approved = args.destination + "@" + args.digest
    args.report.parent.mkdir(parents=True, exist_ok=True)
    # Restrict the test transport switch to loopback registries. Azure uses HTTPS and its normal credential store.
    if args.local_http and any(v.split(":")[0] != "127.0.0.1" for v in [args.source, args.destination]):
        raise ValueError("The local HTTP fixture requires loopback registries")
    descriptor = json.loads(run(args.oras, "manifest", "fetch", "--descriptor", *plain, source))
    types = {"application/vnd.oci.image.manifest.v1+json", "application/vnd.docker.distribution.manifest.v2+json"}
    if descriptor["digest"] != args.digest or descriptor["mediaType"] not in types:
        raise ValueError("Scan and promote one concrete platform manifest at a time")
    scan = [args.trivy, "image", "--image-src", "remote", "--scanners", "vuln,secret", "--severity", "HIGH,CRITICAL",
            "--exit-code", "1", "--format", "json", "--output", args.report, "--no-progress",
            "--secret-config", Path(__file__).with_name("trivy-secret.yaml")]
    if args.cache_dir:
        scan.extend(["--cache-dir", args.cache_dir])
    if args.local_http:
        scan.append("--insecure")
    run(*scan, source)
    report = json.loads(args.report.read_text(encoding="utf-8-sig"))
    if report["ArtifactName"] != source or report["ArtifactType"] != "container_image":
        raise ValueError("Scanner results do not describe the quarantined container digest")
    copy = ["--from-plain-http", "--to-plain-http"] if args.local_http else []
    run(args.oras, "cp", *copy, source, args.destination + ":sha256-" + args.digest.split(":")[1])
    descriptor = json.loads(run(args.oras, "manifest", "fetch", "--descriptor", *plain, approved))
    if descriptor["digest"] != args.digest:
        raise ValueError("The approved registry returned a different manifest digest")
    with tempfile.TemporaryDirectory() as temp:
        patch = Path(temp) / "patch.json"
        patch.write_text(json.dumps({"data": {args.digest.split(":")[1]: approved}}))
        run("kubectl", "--kubeconfig", args.kubeconfig, "-n", "artifact-trust", "patch", "configmap", "approved-images",
            "--type=merge", "--patch-file", patch)
    print(approved)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True)
    parser.add_argument("--destination", required=True)
    parser.add_argument("--digest", required=True)
    parser.add_argument("--kubeconfig", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--trivy", default="trivy")
    parser.add_argument("--oras", default="oras")
    parser.add_argument("--cache-dir", type=Path)
    parser.add_argument("--local-http", action="store_true")
    main(parser.parse_args())
