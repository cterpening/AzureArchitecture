"""Deploy one expense ZIP privately and exercise the gateway, directory and real SQL Server database."""
import argparse
import base64
import hashlib
import hmac
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
import tempfile
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from package import package

EMPLOYEE = "00000000-0000-4000-8000-000000000001"
OTHER = "00000000-0000-4000-8000-000000000002"
SQLCMD = "/opt/mssql-tools18/bin/sqlcmd"
REQUEST = """import json,ssl,sys,urllib.request,urllib.error
url,method,raw,headers=sys.argv[1:]
req=urllib.request.Request(url,data=raw.encode() if raw else None,headers=json.loads(headers),method=method)
try:
 r=urllib.request.urlopen(req,context=ssl.create_default_context(cafile='/ca.crt'),timeout=16)
except urllib.error.HTTPError as e:
 r=e
print(json.dumps([r.status,r.read().decode()]))
"""
DEPLOY = """import hashlib,os,pathlib,sys,urllib.request,urllib.error
role,token,checksum=sys.argv[1:]
archive=b'fixture' if token=='invalid' else pathlib.Path('/release/expenses.zip').read_bytes()
req=urllib.request.Request('http://scm:8080/'+role,data=archive,headers={'Authorization':'Bearer '+token,'Package-SHA256':checksum},method='POST')
try:
 r=urllib.request.urlopen(req,timeout=60)
except urllib.error.HTTPError as e:
 r=e
print(r.status)
"""


def wait(action, label, timeout=150):
    deadline = time.monotonic() + timeout
    last = None
    while time.monotonic() < deadline:
        try:
            if action():
                return
        except RuntimeError as exc:
            last = exc
        time.sleep(2)
    raise AssertionError("Timed out waiting for " + label) from last


def main(args):
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        tls = work / "tls"
        release = work / "release"
        tls.mkdir()
        if args.release:
            shutil.copytree(args.release, release)
            digest = hashlib.sha256((release / "expenses.zip").read_bytes()).hexdigest()
            assert (release / "expenses.sha256").read_text().split()[0] == digest
        else:
            digest = package(release, args.npm)
        def cert(*cmd):
            subprocess.run([args.openssl, *cmd], cwd=tls, check=True, capture_output=True)
        cert("req","-x509","-newkey","rsa:2048","-nodes","-days","1","-subj","/CN=ExpenseFixtureCA","-keyout","ca.key","-out","ca.crt",
             "-addext","basicConstraints=critical,CA:TRUE","-addext","keyUsage=critical,keyCertSign,cRLSign")
        cert("req","-new","-newkey","rsa:2048","-nodes","-subj","/CN=expenses.example.test","-keyout","server.key","-out","server.csr")
        (tls/"san.ext").write_text("subjectAltName=DNS:expenses.example.test,DNS:web-gate,DNS:directory-gate\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nbasicConstraints=critical,CA:FALSE\n")
        cert("x509","-req","-in","server.csr","-CA","ca.crt","-CAkey","ca.key","-CAcreateserial","-days","1","-extfile","san.ext","-out","server.crt")
        (tls / "server.key").chmod(0o644)
        # Keep the signing private key outside the directory mounted into the test services.
        (tls / "ca.key").rename(work / "ca.key")
        env = os.environ | {"EXPENSE_FIXTURE_DIR": str(work).replace("\\","/")}
        for key in ["SA","SIGNER","WEB_HEADER","DIR_HEADER","WEB_SQL","DIR_SQL","DEPLOY"]:
            env["EXPENSE_" + key] = "T!a9" + secrets.token_hex(20)
        compose = ["docker","compose","-p","expense-" + uuid.uuid4().hex[:8],"-f",str(ROOT/"tests/compose.yaml")]
        def command(*cmd,data=None,check=True,extra=None):
            result = subprocess.run([*compose,*cmd],input=data,text=True,capture_output=True,env=env | (extra or {}))
            if check and result.returncode:
                raise RuntimeError("Compose command failed: " + result.stderr[-1200:] + result.stdout[-700:])
            return result
        def exe(service,*cmd,**kwargs):
            return command("exec","-T",service,*cmd,**kwargs)
        def sql(database, statement=None, file=None, role="SA", check=True):
            login = "sa" if role=="SA" else "fixture_" + role
            key = {"SA":"SA","web":"WEB_SQL","directory":"DIR_SQL"}[role]
            args = [SQLCMD,"-b","-C","-S","localhost","-U",login,"-d",database]
            args += ["-i",file] if file else ["-Q",statement]
            return command("exec","-T","-e","SQLCMDPASSWORD="+env["EXPENSE_"+key],"sql",*args,check=check)
        def token(sub,aud="api://web"):
            b64=lambda data:base64.urlsafe_b64encode(data).decode().rstrip("=")
            body=b64(json.dumps({"sub":sub,"aud":aud},separators=(",",":")).encode())
            return body+"."+b64(hmac.new(env["EXPENSE_SIGNER"].encode(),body.encode(),hashlib.sha256).digest())
        def http(path,body=None,actor=EMPLOYEE,key=None,extra=None):
            headers={"Content-Type":"application/json"} | (extra or {})
            if actor:
                headers["Authorization"]="Bearer "+token(actor)
            if key:
                headers["Idempotency-Key"]=key
            r=exe("client","python","-c",REQUEST,"https://expenses.example.test:8443"+path,"POST" if body is not None else "GET",
                  json.dumps(body) if body is not None else "",json.dumps(headers))
            code,text=json.loads(r.stdout)
            return code,json.loads(text) if text.startswith("{") else text
        try:
            command("up","-d","sql","scm","agent","client","identity")
            wait(lambda: sql("master","select 1",check=False).returncode==0,"SQL Server startup",timeout=420)
            sql("master","CREATE DATABASE expenses")
            sql("expenses",file="/fixture/schema.sql")
            sql("expenses",file="/fixture/schema.sql")
            for role in ["web","directory"]:
                password=env["EXPENSE_"+("WEB_SQL" if role=="web" else "DIR_SQL")]
                sql("master",f"CREATE LOGIN fixture_{role} WITH PASSWORD='{password}'")
                sql("expenses",f"CREATE USER fixture_{role} FOR LOGIN fixture_{role}; ALTER ROLE expense_{role} ADD MEMBER fixture_{role}")
            sql("expenses",f"INSERT expenses.EmployeeDirectory VALUES ('{EMPLOYEE}','Ada Manager','ada@example.test'),('{OTHER}','Sam Manager','sam@example.test')")
            assert sql("expenses","SELECT * FROM expenses.EmployeeDirectory",role="web",check=False).returncode
            assert sql("expenses","SELECT * FROM expenses.Reports",role="directory",check=False).returncode
            assert exe("agent","python","-c",DEPLOY,"web","invalid",digest).stdout.strip()=="403"
            assert exe("agent","python","-c",DEPLOY,"web",env["EXPENSE_DEPLOY"],"0"*64).stdout.strip()=="422"
            for role in ["directory","web"]:
                assert exe("agent","python","-c",DEPLOY,role,env["EXPENSE_DEPLOY"],digest).stdout.strip()=="201"
            command("up","-d","directory","directory-gate","web","web-gate","edge")
            wait(lambda: http("/expenses",{})[0]==400,"authenticated gateway route")
            assert http("/expenses",{},actor=None)[0]==401
            assert http("/manager/"+EMPLOYEE)[0]==404 and http("/scm")[0]==404
            for host,port in [("web-gate",8443),("directory-gate",8443),("sql",1433),("scm",8080)]:
                result=exe("client","python","-c","import socket,sys; socket.create_connection((sys.argv[1],int(sys.argv[2])),2)",host,str(port),check=False)
                assert result.returncode, host
            report_id=str(uuid.uuid4())
            body={"amountCents":1250,"description":"Rail fare"}
            status,report=http("/expenses",body,key=report_id,extra={"x-ms-client-principal-id":OTHER})
            assert status==201 and report["managerEmail"]=="ada@example.test" and report["amountCents"]==1250, (status,report)
            assert http("/expenses",body,key=report_id)[0]==200
            assert http("/expenses",dict(body,amountCents=1300),key=report_id)[0]==409
            assert http("/expenses/"+report_id,actor=OTHER)[0]==404
            assert http("/expenses",dict(body,managerEmail="spoof@example.test"),key=str(uuid.uuid4()))[0]==400
            assert http("/expenses",body,actor=str(uuid.uuid4()),key=str(uuid.uuid4()))[0]==404
            command("stop","sql")
            assert http("/expenses/"+report_id)[0]==503
            command("start","sql")
            wait(lambda: sql("expenses","SELECT 1",check=False).returncode==0,"database recovery")
            assert http("/expenses/"+report_id)==(200,report)
            print("Verified one private ZIP for both roles, TLS gateway submission, real SQL permissions/persistence, private manager lookup, owner isolation, duplicate and conflicting requests, direct public denial and database recovery.")
        except Exception:
            print(command("ps", "--all",check=False).stdout)
            print(command("logs","--no-color","--tail","8","edge","web-gate","directory-gate","web","directory",check=False).stdout)
            raise
        finally:
            command("down","--volumes","--remove-orphans",check=False)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--openssl",default="openssl")
    parser.add_argument("--npm",default=shutil.which("npm.cmd") or shutil.which("npm") or "npm")
    parser.add_argument("--release",type=Path,help="Reuse the output directory from package.py")
    main(parser.parse_args())
