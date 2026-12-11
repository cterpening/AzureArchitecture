"""Exercise archive and recovery after stopping an isolated primary. Requires local Docker Compose."""
import json
import os
from pathlib import Path
import secrets
import subprocess
import time
from uuid import uuid4

HERE = Path(__file__).resolve().parent


def main():
    project = "fabric-recovery-" + uuid4().hex[:10]
    env = {**os.environ, "FIXTURE_SQL_PASSWORD": secrets.token_urlsafe(22)}
    def compose(*args, **kwargs):
        return subprocess.run(["docker", "compose", "-p", project, *args], cwd=HERE, env=env,
                              text=True, check=True, **kwargs)
    try:
        compose("build", "capture", "recover")
        compose("up", "-d", "--wait", "primary", "secondary", "archive")
        captured = compose("run", "--rm", "-T", "capture", "capture", stdout=subprocess.PIPE)
        receipt = json.loads(captured.stdout)
        started = time.perf_counter()
        compose("stop", "primary")
        recovered = compose("run", "--rm", "-T", "recover", "restore", input=json.dumps(receipt), stdout=subprocess.PIPE)
        result = json.loads(recovered.stdout)
        result["outageToVerifiedReportSeconds"] = round(time.perf_counter() - started, 4)
        repeated = compose("run", "--rm", "-T", "recover", "repeat", input=json.dumps(receipt), stdout=subprocess.PIPE)
        result.update(json.loads(repeated.stdout))
        print(json.dumps(result, indent=2))
    finally:
        compose("down", "--volumes")


if __name__ == "__main__":
    main()
