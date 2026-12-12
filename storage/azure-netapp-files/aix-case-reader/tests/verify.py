"""Rebuild the reader for IBM Java 8 and Red Hat UBI 9 Java 17 and compare actual document retrieval."""
import base64
import hashlib
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
import tempfile
import time
from uuid import uuid4

HERE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(HERE))
from compare import compare, receipt

SQL = "jonathanpotts/babelfishpg@sha256:a2c5e6381b2984c251d25ac22171d095e95e5156e45770dd6c0da10384c7712b"
PNG = base64.b64decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j3S8AAAAASUVORK5CYII=")


def pdf():
    chunks = [b"<< /Type /Catalog /Pages 2 0 R >>", b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
              b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 72 72] >>"]
    stream = bytearray(b"%PDF-1.4\n")
    offsets = []
    for n, obj in enumerate(chunks, 1):
        offsets.append(len(stream))
        stream.extend(f"{n} 0 obj\n".encode() + obj + b"\nendobj\n")
    start = len(stream)
    stream.extend(b"xref\n0 4\n0000000000 65535 f \n")
    for offset in offsets:
        stream.extend(f"{offset:010} 00000 n \n".encode())
    stream.extend(f"trailer\n<< /Size 4 /Root 1 0 R >>\nstartxref\n{start}\n%%EOF\n".encode())
    return bytes(stream)


def verify():
    name = "aix-case-" + uuid4().hex[:10]
    source, target, fixture = [f"{name}-{suffix}" for suffix in ("source", "target", "fixture")]
    server = name + "-sql"
    password = secrets.token_urlsafe(26)
    env = dict(os.environ, CASE_DB_USER="cases", CASE_DB_PASSWORD=password)

    def docker(*args, check=True, **kw):
        return subprocess.run(["docker", *args], env=env, check=check, text=True, **kw)

    with tempfile.TemporaryDirectory() as temp:
        base = Path(temp)
        legacy, archive, out = [base / folder for folder in ("nas", "anf", "receipts")]
        (legacy / "files").mkdir(parents=True)
        (legacy / "files/scan.png").write_bytes(PNG)
        (legacy / "files/notice.pdf").write_bytes(pdf())
        shutil.copytree(legacy, archive)
        out.mkdir(mode=0o777)
        out.chmod(0o777)

        def app(image, store, path, *args, success=True, loader=False):
            jdbc = ("jdbc:derby:memory:cases;create=true" if store == "legacy" else
                    "jdbc:sqlserver://store:1433;databaseName=master;encrypt=false")
            result = docker("run", "--rm", "--read-only", "--user", "185:0", "--tmpfs", "/tmp:mode=1777", "--network",
                            "none" if store == "legacy" else name, "-e", "CASE_DB_USER", "-e", "CASE_DB_PASSWORD",
                            "-e", "CASE_JDBC_URL=" + jdbc, "--mount", f"type=bind,src={path},dst=/archive,readonly",
                            "--mount", f"type=bind,src={out},dst=/out", *(["--entrypoint", "java"] if loader else []),
                            image, *(["-cp", "/app:/app/lib/*", "LoadIndex"] if loader else []), *args,
                            check=False, capture_output=True)
            if success != (result.returncode == 0):
                raise RuntimeError(result.stderr)
            return result

        try:
            for stage, image in (("reference-fixture", source), ("target-fixture", fixture), ("production", target)):
                docker("build", "--target", stage, "-t", image, str(HERE), stdout=subprocess.DEVNULL)
            docker("network", "create", "--internal", name, stdout=subprocess.DEVNULL)
            docker("run", "-d", "--network", name, "--network-alias", "store", "--name", server, SQL,
                   "-u", "cases", "-p", password, stdout=subprocess.DEVNULL)
            for _ in range(120):
                ready = docker("exec", server, "bash", "-c", 'test "$(cat /proc/1/comm)" = postgres && echo > /dev/tcp/127.0.0.1/1433',
                               check=False, capture_output=True)
                if ready.returncode == 0:
                    break
                time.sleep(1)
            else:
                raise TimeoutError("SQL protocol did not start")
            app(source, "legacy", legacy, "source", "/archive", "/out/source.tsv")
            app(fixture, "target", archive, "schema")
            for _ in range(2):
                app(target, "target", archive, "/out/source.tsv", loader=True)
            def capture(filename, success=True):
                return app(target, "target", archive, "/archive", "/out/" + filename, success=success)
            capture("target.tsv")
            baseline = out / "source.tsv"
            result = compare(baseline, out / "target.tsv")
            assert result["match"] and result["sourceCases"] == 2 and result["sourceDocuments"] == 3
            assert receipt(baseline)[1][("CASE001", "scan")] == (
                "files/scan.png", str(len(PNG)), hashlib.sha256(PNG).hexdigest())
            capture("target.tsv", success=False)
            (archive / "files/scan.png").write_bytes(PNG + b"x")
            capture("corrupt.tsv")
            assert compare(baseline, out / "corrupt.tsv")["changed"] == 1
            (archive / "files/scan.png").unlink()
            capture("missing.tsv", success=False)
            assert not (out / "missing.tsv").exists()
            (archive / "files/scan.png").write_bytes(PNG)
            app(fixture, "target", archive, "remap")
            app(target, "target", archive, "/out/source.tsv", loader=True, success=False)
            capture("wrong-link.tsv")
            assert compare(baseline, out / "wrong-link.tsv")["changed"] == 1
            wrong = out / "marker.tsv"
            wrong.write_text(baseline.read_text().replace("close-0007", "close-0008"), encoding="utf-8")
            assert not compare(baseline, wrong)["match"]
            print(json.dumps(result, indent=2))
        finally:
            docker("rm", "-f", "-v", server, check=False, capture_output=True)
            docker("network", "rm", name, check=False, capture_output=True)
            docker("image", "rm", source, target, fixture, check=False, capture_output=True)


if __name__ == "__main__":
    verify()
