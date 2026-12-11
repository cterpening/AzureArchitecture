"""Run the isolated Databricks/Fabric interoperability fixture with a new volume for every invocation."""
import os
from pathlib import Path
import secrets
import subprocess
from uuid import uuid4

root = Path(__file__).resolve().parent
project = "smb-catalog-" + uuid4().hex[:10]
env = {**os.environ, "FIXTURE_SQL_PASSWORD": secrets.token_urlsafe(22)}


def compose(*args):
    subprocess.run(["docker","compose","--project-name",project,*args], check=True, cwd=root, env=env)


if __name__ == "__main__":
    try:
        compose("build", "publish", "report")
        compose("up", "-d", "--wait", "sql")
        compose("run", "--rm", "publish")
        compose("run", "--rm", "report")
    finally:
        compose("down", "--volumes")
