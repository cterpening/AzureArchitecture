"""Rehearse image staging and recovery against a fresh local Azurite Blob endpoint."""
import argparse
import base64
from contextlib import ExitStack
from hashlib import sha256
import os
from pathlib import Path
import secrets
import socket
import subprocess
import sys
from tempfile import TemporaryDirectory
import time

from azure.core.exceptions import ServiceRequestError, ServiceResponseError
from azure.storage.blob import BlobServiceClient

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from transfer import retrieve, stage


def exercise(entry):
    with ExitStack() as stack:
        folder = Path(stack.enter_context(TemporaryDirectory()))
        key = base64.b64encode(secrets.token_bytes(64)).decode()
        account = "powerpilot"
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        proc = subprocess.Popen(["node", entry, "--location", folder, "--blobHost", "127.0.0.1", "--blobPort", str(port), "--silent"],
                                env=dict(os.environ, AZURITE_ACCOUNTS=account + ":" + key), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        def stop():
            proc.terminate()
            proc.wait(timeout=15)
        stack.callback(stop)
        client = BlobServiceClient(f"http://127.0.0.1:{port}/{account}", credential=key, api_version="2023-11-03", retry_total=0)
        end = time.monotonic() + 45
        while True:
            try:
                container = client.create_container("skytap-power-pilot")
                break
            except (ServiceRequestError, ServiceResponseError):
                if time.monotonic() >= end or proc.poll() is not None:
                    raise
                time.sleep(.3)
        for platform in ("aix", "ibmi"):
            source = folder / (platform + ".source")
            source.write_bytes(secrets.token_bytes(17003))
            ids = platform, "wave-1", "LPAR1"
            manifest = stage(container, *ids, source)
            assert manifest == stage(container, *ids, source)
            destination = folder / (platform + ".retrieved")
            expected = sha256(source.read_bytes()).hexdigest()
            assert manifest == retrieve(container, *ids, expected, destination)
            assert source.read_bytes() == destination.read_bytes()
            try:
                retrieve(container, *ids, expected, destination)
            except FileExistsError:
                pass
            else:
                raise AssertionError("Replaced an existing destination")
            source.write_bytes(b"a later unapproved backup")
            try:
                stage(container, *ids, source)
            except ValueError:
                pass
            else:
                raise AssertionError("Replaced the original manifest")
            container.get_blob_client("/".join([*ids, "images", expected])).upload_blob(b"changed", overwrite=True)
            corrupt = folder / (platform + ".corrupt")
            try:
                retrieve(container, *ids, expected, corrupt)
            except ValueError:
                pass
            else:
                raise AssertionError("Corrupt image accepted")
            assert not corrupt.exists()
    print("Azurite verified both binary transfers, replay, manifest conflict, corruption and destination protection.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("azurite_blob_js", help="Path to azurite/dist/src/blob/main.js from npm azurite@3.35.0")
    exercise(parser.parse_args().azurite_blob_js)
