"""Run all application tests against a dedicated loopback Azurite Blob process."""
import argparse
import base64
import os
from pathlib import Path
import secrets
import socket
import subprocess
import sys
import tempfile
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--azurite-blob-js", type=Path, required=True,
                        help="Path to the installed azurite/dist/src/blob/main.js")
    args = parser.parse_args()
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    key = base64.b64encode(secrets.token_bytes(64)).decode()
    env = dict(os.environ, AZURITE_ACCOUNTS=f"classification:{key}")
    with tempfile.TemporaryDirectory() as tmp:
        process = subprocess.Popen(["node", str(args.azurite_blob_js), "--blobHost", "127.0.0.1",
                                    "--blobPort", str(port), "--skipApiVersionCheck", "--silent",
                                    "--disableTelemetry", "--location", tmp], env=env, stdout=subprocess.DEVNULL)
        try:
            for _ in range(100):
                if process.poll() is not None:
                    raise RuntimeError("The Azurite process exited during startup.")
                try:
                    with socket.create_connection(("127.0.0.1", port), 0.2):
                        break
                except OSError:
                    time.sleep(0.1)
            else:
                raise TimeoutError("Azurite did not start.")
            env["CLASSIFICATION_TEST_STORAGE"] = (
                f"DefaultEndpointsProtocol=http;AccountName=classification;AccountKey={key};"
                f"BlobEndpoint=http://127.0.0.1:{port}/classification;"
            )
            return subprocess.run([sys.executable, "-m", "unittest", "discover", "-s", "tests", "-v"],
                                  cwd=Path(__file__).resolve().parents[1], env=env).returncode
        finally:
            process.terminate()
            process.wait(timeout=15)


if __name__ == "__main__":
    sys.exit(main())
