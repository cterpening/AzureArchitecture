"""Start two emulators and a copy worker with only an internal Docker network."""
import base64
import os
from pathlib import Path
import secrets
import subprocess
from uuid import uuid4


def main():
    env = dict(os.environ, PRIVATE_TEST_PASSWORD=secrets.token_hex(24),
               PRIVATE_TEST_STORAGE_KEY=base64.b64encode(secrets.token_bytes(32)).decode())
    compose = ["docker", "compose", "-p", "privatefinance" + uuid4().hex, "-f", str(Path(__file__).with_name("compose.yaml"))]
    try:
        subprocess.run(compose + ["up", "--build", "--abort-on-container-exit", "--exit-code-from", "copy"], env=env, check=True)
    finally:
        subprocess.run(compose + ["down", "--volumes", "--rmi", "local"], env=env, check=True)


if __name__ == "__main__":
    main()
