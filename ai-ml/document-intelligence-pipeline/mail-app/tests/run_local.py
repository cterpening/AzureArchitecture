"""Run all PDF worker tests against a fresh loopback-only Azurite Blob process."""
import argparse
import base64
import os
from pathlib import Path
import secrets
import shutil
import socket
import subprocess
import sys
import tempfile
import time


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--azurite", default="azurite-blob", help="Azurite blob executable or its dist/src/blob/main.js")
    args = parser.parse_args()
    command = [shutil.which(args.azurite) or args.azurite]
    if args.azurite.endswith(".js"):
        command.insert(0, shutil.which("node") or "node")
    with socket.socket() as reservation:
        reservation.bind(("127.0.0.1", 0))
        port = reservation.getsockname()[1]
    key = base64.b64encode(secrets.token_bytes(64)).decode()
    env = {**os.environ, "AZURITE_ACCOUNTS": f"formsfixture:{key}",
           "PDF_TEST_AZURITE": f"DefaultEndpointsProtocol=http;AccountName=formsfixture;AccountKey={key};BlobEndpoint=http://127.0.0.1:{port}/formsfixture;"}
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory() as tmp:
        with subprocess.Popen([*command, "--silent", "--location", tmp, "--blobHost", "127.0.0.1",
                               "--blobPort", str(port)], env=env) as service:
            try:
                deadline = time.monotonic() + 30
                while True:
                    if service.poll() is not None or time.monotonic() > deadline:
                        raise RuntimeError("The local Blob service did not start.")
                    try:
                        with socket.create_connection(("127.0.0.1", port), timeout=0.3):
                            break
                    except OSError:
                        time.sleep(0.1)
                subprocess.run([sys.executable, "-m", "unittest", "discover", "-s", "tests", "-v"],
                               env=env, cwd=root, check=True)
            finally:
                service.terminate()


if __name__ == "__main__":
    main()
