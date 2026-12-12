"""Exercise routed private App Service DNS, TLS, application, SCM denial and dependency access."""
import argparse
import json
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
import time
import uuid

ROOT=Path(__file__).resolve().parent
APP="safe.azurewebsites.net"
SCM="safe.scm.azurewebsites.net"
PE="172.27.18.4"

def exercise(work,openssl):
    tls=work/"tls"
    tls.mkdir()
    def cert(*args):
        subprocess.run([openssl,*args],cwd=work,capture_output=True,check=True)
    cert("req","-x509","-newkey","rsa:2048","-nodes","-days","1","-subj","/CN=PrivateWebFixture","-keyout","ca.key","-out","ca.crt",
         "-addext","basicConstraints=critical,CA:TRUE","-addext","keyUsage=critical,keyCertSign,cRLSign")
    cert("req","-new","-newkey","rsa:2048","-nodes","-subj","/CN="+APP,"-keyout","tls/server.key","-out","request.csr")
    hosts=[APP,SCM,"safe.blob.core.windows.net","safe.vault.azure.net","dependencies"]
    (work/"san.ext").write_text("subjectAltName="+",".join("DNS:"+h for h in hosts)+"\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nbasicConstraints=critical,CA:FALSE\n")
    cert("x509","-req","-in","request.csr","-CA","ca.crt","-CAkey","ca.key","-CAcreateserial","-days","1","-extfile","san.ext","-out","tls/server.crt")
    (tls/"server.key").chmod(0o644)
    (tls/"ca.crt").write_bytes((work/"ca.crt").read_bytes())
    env=os.environ | {"ONPREM_FIXTURE":work.as_posix()} | {"ONPREM_"+name:secrets.token_hex(20) for name in ["BLOB","VAULT","IDENTITY"]}
    compose=["docker","compose","-p","private-web-"+uuid.uuid4().hex[:8],"-f",str(ROOT/"compose.yaml")]
    def command(*args,check=True):
        run=subprocess.run([*compose,*args],env=env,capture_output=True,text=True)
        if check and run.returncode:
            raise RuntimeError(run.stderr[-1000:]+run.stdout[-400:])
        return run
    def exe(svc,*args,check=True):
        return command("exec","-T",svc,*args,check=check)
    def probe(mode,host,extra):
        return json.loads(exe("corp","python","/probe.py",mode,host,extra).stdout)
    def eventually(action,label):
        end=time.monotonic()+55
        error=None
        while time.monotonic()<end:
            try:
                if action():
                    return
            except RuntimeError as exc:
                error=exc
            time.sleep(1)
        raise AssertionError(label) from error
    try:
        command("up","-d","router","corp","public","unauthorized","forwarder-net","resolver-net","endpoint-net","app","identity","dependencies")
        # Unmasqueraded bridges carry routed source addresses. Remove the Docker default route in every routed namespace.
        for service in ["corp","unauthorized","forwarder-net","resolver-net","endpoint-net","router"]:
            exe(service,"ip","route","del","default")
        for service,net,ranges in [("corp",16,[17,18]),("unauthorized",19,[18]),("forwarder-net",16,[17]),("resolver-net",17,[16]),("endpoint-net",18,[16,19])]:
            for subnet in ranges:
                exe(service,"ip","route","add",f"172.27.{subnet}.0/24","via",f"172.27.{net}.254")
        exe("corp","python","-c","open('/etc/resolv.conf','w').write('nameserver 172.27.16.53\\noptions attempts:1 timeout:2\\n')")
        command("up","-d","forwarder","resolver","endpoint-tls","firewall")
        for host,alias in [(APP,"safe.privatelink.azurewebsites.net"),(SCM,"safe.scm.privatelink.azurewebsites.net")]:
            for transport in ["udp","tcp"]:
                def resolves():
                    code,records=probe("dns",host,transport)
                    return code==0 and [host,5,alias] in records and [alias,1,PE] in records
                eventually(resolves,f"{host} {transport} private CNAME and address")
        eventually(lambda:probe("http",APP,"/")[0]==200,"private app TLS")
        assert json.loads(probe("http",APP,"/")[1])=={"service":"private-multitenant-app"}
        assert probe("http",SCM,"/")[0]==401
        assert probe("dns","outside.example","udp")==[3,[]]
        assert exe("corp","python","/probe.py","http","safe.privatelink.azurewebsites.net","/",check=False).returncode
        assert exe("public","python","-c","import socket; socket.create_connection(('172.27.18.4',443),2)",check=False).returncode
        # The other routed subnet reaches the endpoint but its source is denied.
        result=exe("unauthorized","python","-c","import http.client,ssl; c=http.client.HTTPSConnection('safe.azurewebsites.net',context=ssl.create_default_context(cafile='/ca.crt')); import socket; c._create_connection=lambda *a,**k:socket.create_connection(('172.27.18.4',443),2); c.request('GET','/'); print(c.getresponse().status)")
        assert result.stdout.strip()=="403"
        eventually(lambda:probe("http",APP,"/dependencies")[0]==200,"app identity and allowed TLS metadata requests")
        command("stop","firewall")
        assert probe("http",APP,"/dependencies")[0]==503
        command("start","firewall")
        eventually(lambda:probe("http",APP,"/dependencies")[0]==200,"restored permitted egress")
        command("stop","resolver")
        assert exe("corp","python","/probe.py","http",APP,"/",check=False).returncode
        command("start","resolver")
        eventually(lambda:probe("http",APP,"/")[0]==200,"recovered conditional forwarding")
        print("Verified UDP/TCP conditional DNS, on-premises TLS to the private app and SCM, denied public and unauthorized routes, identity-scoped HTTPS dependencies, and recovery after resolver and egress interruptions.")
    except Exception:
        print(command("ps","--all",check=False).stdout)
        print(command("logs","--no-color","--tail","4","endpoint-tls","forwarder","resolver","firewall",check=False).stdout)
        raise
    finally:
        command("down","--volumes","--remove-orphans",check=False)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--openssl",default="openssl")
    args=parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        exercise(Path(tmp),args.openssl)
