"""Execute the production web and API code over TLS against a real, disposable Cosmos DB emulator."""
import argparse
import base64
import json
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
import time
from uuid import uuid4

TESTS = Path(__file__).resolve().parent
REQUEST = """
const [url, token] = process.argv.slice(1)
fetch(url, {headers: token ? {authorization: token} : {}, signal: AbortSignal.timeout(15000)})
  .then(async response => console.log(JSON.stringify([response.status, await response.json()])))
  .catch(() => console.log(JSON.stringify([0, {}])))
"""


def until(action, label, timeout=150):
    deadline = time.monotonic() + timeout
    last = None
    while time.monotonic() < deadline:
        try:
            last = action()
            if last:
                return last
        except (OSError, RuntimeError) as err:
            last = str(err)
        time.sleep(2)
    raise AssertionError(f"{label}: {last}")


class Stack:
    def __init__(self, work, openssl, overlays=()):
        self.work = work
        self.cmd = ["docker", "compose", "-p", "ase-" + uuid4().hex[:10], "-f", str(TESTS / "compose.yaml")]
        for overlay in overlays:
            self.cmd += ["-f", str(overlay)]
        self.env = os.environ | {"ASE_FIXTURE_DIR": work.as_posix(), "ASE_FIXTURE_SIGNER": secrets.token_hex(24),
                                 "ASE_WEB_HEADER": secrets.token_hex(24), "ASE_API_HEADER": secrets.token_hex(24)}
        (work / "emulator.key").write_text(base64.b64encode(secrets.token_bytes(32)).decode(), encoding="ascii")
        subprocess.run([openssl, "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1", "-keyout", str(work / "tls.key"),
                        "-out", str(work / "tls.crt"), "-subj", "/CN=catalog.example.test", "-addext",
                        "subjectAltName=DNS:catalog.example.test,DNS:web-gate,DNS:api-gate,DNS:data,DNS:edge,DNS:redis"],
                       check=True, capture_output=True)

    def compose(self, *args, check=True):
        result = subprocess.run(self.cmd + list(args), env=self.env, text=True, capture_output=True, timeout=180)
        if check and result.returncode:
            raise RuntimeError(result.stderr or result.stdout)
        return result.stdout.strip()

    def token(self, subject, audience):
        return self.compose("exec", "-T", "identity", "node", "/src/fixture.cjs", "token", subject, audience)

    def request(self, container, url, authorization=""):
        return json.loads(self.compose("exec", "-T", container, "node", "-e", REQUEST, url, authorization))

    def start(self):
        self.compose("up", "-d")
        def seed():
            self.compose("exec", "-T", "data", "node", "/src/fixture.cjs", "seed")
            return True
        until(seed, "Cosmos fixture did not start")

    def close(self):
        self.compose("down", "-v", "--remove-orphans")


def exercise(work, openssl):
    stack = Stack(work, openssl)
    try:
        stack.start()
        public = "https://catalog.example.test:8443/catalog"
        member = "Bearer " + stack.token("member", "api://web-registration")
        featured = {"featured": {"id": "featured", "title": "Private Cosmos fixture"}}
        until(lambda: stack.request("client", public, member) == [200, featured], "authenticated catalog")
        assert stack.request("client", public)[0] == 401
        wrong_audience = "Bearer " + stack.token("member", "api://api-registration")
        assert stack.request("client", public, wrong_audience)[0] == 401
        assert stack.request("client", "https://catalog.example.test:8443/other", member)[0] == 404
        for private in ["web-gate", "api-gate", "data"]:
            assert stack.request("client", f"https://{private}:8443/catalog", member)[0] == 0
        assert stack.request("web", "https://api-gate:8443/catalog", wrong_audience)[0] == 401
        assert stack.request("web", "https://data:8443/catalog", member)[0] == 0
        assert stack.request("api", "https://data:8443/dbs/catalog/colls/items/docs/featured", member)[0] == 403
        stack.compose("stop", "db")
        until(lambda: stack.request("client", public, member)[0] == 502, "readiness when the database is down")
        stack.compose("start", "db")
        until(lambda: stack.request("client", public, member) == [200, featured], "recovered persisted data")
        print("Verified gateway TLS, both identities, private API and data access, denied callers, and recovery of the stored Cosmos document.")
    finally:
        stack.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--openssl", default="openssl")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as scratch:
        exercise(Path(scratch), args.openssl)
