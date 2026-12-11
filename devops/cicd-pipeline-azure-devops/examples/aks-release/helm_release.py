"""Package a versioned Helm chart once and deploy that checked artifact to each environment."""
import argparse
import hashlib
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parent
PACKAGE = "release-chart.tgz"


def checksum(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def package(args):
    args.artifacts.mkdir(parents=True, exist_ok=True)
    chart = str(ROOT / "chart")
    fixture = "registry.example/release-app@sha256:" + "0" * 64
    subprocess.run([args.helm, "lint", "--strict", chart, "--set-string", "image=" + fixture,
                    "--set-string", "revision=" + args.revision], check=True)
    subprocess.run([args.helm, "package", chart, "--version", args.version, "--app-version", args.revision,
                    "--destination", str(args.artifacts)], check=True)
    archive = args.artifacts / PACKAGE
    (args.artifacts / f"release-app-{args.version}.tgz").replace(archive)
    (args.artifacts / "chart.sha256").write_text(checksum(archive) + "\n", encoding="ascii")


def deploy(args):
    archive = args.artifacts / PACKAGE
    if (args.artifacts / "chart.sha256").read_text(encoding="ascii").strip() != checksum(archive):
        raise ValueError("The release chart checksum differs from the published artifact")
    metadata = subprocess.check_output([args.helm, "show", "chart", str(archive)], text=True)
    versions = [line.partition(":")[2].strip().strip("\"'") for line in metadata.splitlines()
                if line.startswith("appVersion:")]
    if versions != [args.revision]:
        raise ValueError("The chart appVersion differs from the release revision")
    subprocess.run([args.helm, "upgrade", "--install", args.release, str(archive),
                    "--namespace", args.namespace, "--kubeconfig", str(args.kubeconfig),
                    "--atomic", "--wait", "--wait-for-jobs", "--timeout", f"{args.timeout}s", "--history-max", "5",
                    "--set-string", "image=" + args.image, "--set-string", "revision=" + args.revision], check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--helm", default="helm")
    actions = parser.add_subparsers(dest="action", required=True)
    build = actions.add_parser("package")
    build.add_argument("--artifacts", type=Path, required=True)
    build.add_argument("--version", required=True)
    build.add_argument("--revision", required=True)
    release = actions.add_parser("deploy")
    release.add_argument("--artifacts", type=Path, required=True)
    release.add_argument("--namespace", required=True)
    release.add_argument("--kubeconfig", type=Path, required=True)
    release.add_argument("--image", required=True)
    release.add_argument("--revision", required=True)
    release.add_argument("--release", default="release-app-helm")
    release.add_argument("--timeout", type=int, default=180)
    options = parser.parse_args()
    (package if options.action == "package" else deploy)(options)
