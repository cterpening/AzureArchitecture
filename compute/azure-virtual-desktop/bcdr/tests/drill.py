"""Run the cutover client against ARM-shaped requests and verify the canary via two actual SMB servers."""
import argparse
from contextlib import ExitStack
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
import time
from unittest.mock import patch
from urllib.parse import parse_qs, urlparse
from uuid import uuid4


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import cutover


def run(*args, **kwargs):
    return subprocess.run(args, capture_output=True, text=True, check=True, timeout=100, **kwargs).stdout.strip()


class Broker(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, status, value=None):
        self.send_response(status)
        self.end_headers()
        if value is not None:
            self.wfile.write(json.dumps(value).encode())

    def dispatch(self):
        uri = urlparse(self.path)
        path = uri.path
        state = self.server.state
        assert self.headers["Authorization"] == "Bearer fixture"
        version = parse_qs(uri.query)["api-version"]
        slot = "primary" if "/primary/" in path else "secondary"
        host = state["hosts"][slot]
        if "/roleAssignments/" in path:
            assert version == [cutover.RBAC]
            if self.command == "GET":
                return self.reply(200, state["roles"][path]) if path in state["roles"] else self.reply(404)
            if self.command == "DELETE":
                del state["roles"][path]
                return self.reply(204)
            assert self.command == "PUT" and not state["roles"], "Two simultaneously entitled feeds"
            payload = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            assert payload["properties"]["roleDefinitionId"].endswith(cutover.USER_ROLE)
            state["roles"][path] = payload
            return self.reply(201, payload)
        assert version == [cutover.AVD]
        if path.endswith("/sessionHosts"):
            return self.reply(200, {"value": [host]})
        if path.endswith("/userSessions"):
            return self.reply(200, {"value": state["users"][slot]})
        assert self.command == "PATCH" and path == host["id"]
        host["properties"].update(json.loads(self.rfile.read(int(self.headers["Content-Length"])))["properties"])
        self.reply(200, host)

    do_GET = do_POST = do_PATCH = do_PUT = do_DELETE = dispatch


def canary(root, run_id, digest=None):
    args = ["pwsh", "-NoProfile", "-NonInteractive", "-File", str(ROOT / "Profile-Canary.ps1"),
            "-Mode", "Read" if digest else "Write", "-RunId", run_id, "-ProfileRoot", str(root)]
    if digest:
        args += ["-ExpectedDigest", digest]
    return json.loads(run(*args))["SHA256"]


def smb(container, name, file, mode):
    share = "//127.0.0.1/profiles"
    staging = "/tmp/" + name
    if mode == "put":
        run("docker", "cp", str(file), container + ":" + staging)
        command = f"put {staging} {name}"
    else:
        command = f"get {name} {staging}"
    run("docker", "exec", container, "smbclient", share, "-N", "-U", "pilot", "-c", command)
    if mode == "get":
        file.parent.mkdir(parents=True, exist_ok=True)
        run("docker", "cp", container + ":" + staging, str(file))


def main(image):
    group = str(uuid4())
    base = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/"
    plan = {"groupId": group}
    state = {"hosts": {}, "users": {"primary": [], "secondary": []}, "roles": {}}
    for slot in ("primary", "secondary"):
        provider = base + slot + "/providers/Microsoft.DesktopVirtualization/"
        plan[slot] = {"pool": provider + "hostPools/" + slot, "app": provider + "applicationGroups/" + slot}
        state["hosts"][slot] = {"id": plan[slot]["pool"] + "/sessionHosts/host-" + slot,
                                "properties": {"status": "Available", "allowNewSession": False}}
    with ExitStack() as close:
        temp = Path(close.enter_context(tempfile.TemporaryDirectory()))
        net = "avd-dr-" + uuid4().hex[:10]
        run("docker", "network", "create", "--internal", net)
        close.callback(subprocess.run, ["docker", "network", "rm", net], capture_output=True)
        servers = {}
        for slot in ("primary", "secondary"):
            name = net + "-" + slot
            servers[slot] = name
            run("docker", "run", "-d", "--network", net, "--name", name, image)
            close.callback(subprocess.run, ["docker", "rm", "-f", name], capture_output=True)
            for _ in range(20):
                try:
                    run("docker", "exec", name, "smbclient", "//127.0.0.1/profiles", "-N", "-U", "pilot", "-c", "ls")
                    break
                except subprocess.CalledProcessError:
                    time.sleep(0.3)
            else:
                raise RuntimeError("SMB startup failed: " + run("docker", "logs", name))
        plan["primary"]["share"] = r"\\east.file.core.windows.net\profiles"
        plan["secondary"]["share"] = r"\\west.file.core.windows.net\profiles"
        settings = temp / "drill.json"
        settings.write_text(json.dumps(plan))
        for slot, other in [("primary", "secondary"), ("secondary", "primary")]:
            statement = "& $env:DRILL_SCRIPT -DrillJson $env:DRILL_JSON -Site $env:DRILL_SITE -WhatIf | ConvertTo-Json -Compress"
            result = run("pwsh", "-NoProfile", "-Command", statement, env={**os.environ, "DRILL_SCRIPT": str(ROOT / "Set-CloudCache.ps1"),
                         "DRILL_JSON": str(settings), "DRILL_SITE": slot})
            assert json.loads(result.splitlines()[-1])["CCDLocations"] == ["type=smb,connectionString=" + plan[r]["share"] for r in (slot, other)]
        broker = ThreadingHTTPServer(("127.0.0.1", 0), Broker)
        broker.state = state
        thread = threading.Thread(target=broker.serve_forever, daemon=True)
        thread.start()
        close.callback(thread.join)
        close.callback(broker.server_close)
        close.callback(broker.shutdown)
        close.enter_context(patch.object(cutover, "BASE", "http://127.0.0.1:" + str(broker.server_port)))
        arm = cutover.Arm("fixture")
        assert cutover.cutover(arm, plan, "primary")["active"] == "primary"
        state["hosts"]["secondary"]["properties"]["status"] = "Unavailable"
        try:
            cutover.cutover(arm, plan, "secondary")
            raise AssertionError("An unavailable destination accepted users")
        except RuntimeError as exc:
            assert "no Available" in str(exc)
        assert state["hosts"]["primary"]["properties"]["allowNewSession"]
        state["hosts"]["secondary"]["properties"]["status"] = "Available"
        relative = Path("AppData/Roaming/AvdRecoveryDrill")
        first, second = temp / "session-primary", temp / "session-secondary"
        run_id = str(uuid4())
        marker = run_id + ".bin"
        digest = canary(first, run_id)
        smb(servers["primary"], marker, first / relative / marker, "put")
        # Simulate completion of asynchronous Cloud Cache flush using real SMB reads and writes.
        smb(servers["primary"], marker, temp / marker, "get")
        smb(servers["secondary"], marker, temp / marker, "put")
        state["users"]["primary"] = [{"id": "pilot-session"}]
        try:
            cutover.cutover(arm, plan, "secondary")
            raise AssertionError("An occupied pool was unpublished")
        except RuntimeError as exc:
            assert "still have sessions" in str(exc)
        assert cutover.assignment(plan["primary"], group) in state["roles"]
        state["users"]["primary"] = []
        run("docker", "stop", servers["primary"])
        assert cutover.cutover(arm, plan, "secondary")["active"] == "secondary"
        assert cutover.cutover(arm, plan, "secondary")["active"] == "secondary"
        smb(servers["secondary"], marker, second / relative / marker, "get")
        assert canary(second, run_id, digest) == digest
        # Create another marker on the recovery desktop and validate both after failback.
        next_id = str(uuid4())
        next_marker = next_id + ".bin"
        next_digest = canary(second, next_id)
        smb(servers["secondary"], next_marker, second / relative / next_marker, "put")
        smb(servers["secondary"], next_marker, temp / next_marker, "get")
        run("docker", "start", servers["primary"])
        for _ in range(20):
            try:
                smb(servers["primary"], next_marker, temp / next_marker, "put")
                break
            except subprocess.CalledProcessError:
                time.sleep(0.3)
        else:
            raise RuntimeError("Primary SMB did not recover")
        assert cutover.cutover(arm, plan, "primary")["active"] == "primary"
        restored = temp / "session-failback"
        for id_, hash_ in [(run_id, digest), (next_id, next_digest)]:
            smb(servers["primary"], id_ + ".bin", restored / relative / (id_ + ".bin"), "get")
            assert canary(restored, id_, hash_) == hash_
        print("Controlled failover and failback preserved single-region desktop access and two profile markers over SMB.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--image", default="avd-smb-drill:local")
    main(parser.parse_args().image)
