"""Run a freshly named TLS/SRV MongoDB proof in two internal Docker networks."""
import json
import os
from pathlib import Path
import secrets
import subprocess
from uuid import uuid4

def main():
    project = "atlas-pe-" + uuid4().hex[:10]
    env = {**os.environ,"FIXTURE_ADMIN_PW":secrets.token_urlsafe(22),"FIXTURE_USER_PW":secrets.token_urlsafe(22)}
    def compose(*args,**kwargs):
        return subprocess.run(["docker","compose","-p",project,*args],cwd=Path(__file__).resolve().parent,
                              env=env,check=True,text=True,**kwargs)
    try:
        compose("build")
        compose("run","--rm","keys")
        compose("up","-d","mongo","dns")
        compose("run","--rm","private")
        cid=compose("ps","-q","mongo",capture_output=True).stdout.strip()
        networks=json.loads(subprocess.check_output(["docker","inspect",cid]))[0]["NetworkSettings"]["Networks"]
        endpoint=networks[project+"_private"]["IPAddress"]
        compose("run","--rm","-e","PRIVATE_IP="+endpoint,"outside")
    finally:
        compose("down","--volumes")

if __name__=="__main__":
    main()
