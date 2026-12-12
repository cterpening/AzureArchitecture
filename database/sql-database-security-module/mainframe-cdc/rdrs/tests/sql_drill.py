"""Observe real SQL Server transaction boundaries during a simulated RDRS interruption."""
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys
import time
from tempfile import TemporaryDirectory
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from witness import BEFORE, AFTER, INITIAL, STOPPED, FINAL, check, vendor_evidence

name = "rdrs-" + uuid4().hex[:8]
env = dict(os.environ,MSSQL_SA_PASSWORD=secrets.token_urlsafe(30) + "1!Aa")
def docker(*args, data=None):
    result = subprocess.run(["docker",*args],env=env,input=data,capture_output=True,encoding="utf-8",errors="replace",timeout=180)
    if result.returncode:
        raise RuntimeError(result.stdout + result.stderr)
    return result.stdout
def sql(text):
    out = docker("exec","-i",name,"sh","-c",'SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" exec /opt/mssql-tools18/bin/sqlcmd -S tcp:127.0.0.1,1433 -C -l 3 -U sa -b -r1 -h -1 -W -s "|"',
                 data="SET NOCOUNT ON;\n"+text+"\nGO\n")
    return [v.strip().split("|") for v in out.splitlines() if v.strip()]
def obs(anchor):
    records = sql(f"SELECT OBSERVED_ID,TARGET_TRANSACTION,OP,ACCOUNT_ID,BEFORE_CENTS,AFTER_CENTS,REVISION_NO FROM dbo.CdcPilotObservation WHERE OBSERVED_ID>{anchor} ORDER BY OBSERVED_ID")
    return [[int(a),int(t),op,k,None if b=="NULL" else int(b),None if v=="NULL" else int(v),int(n)] for a,t,op,k,b,v,n in records]
def rows():
    return {key.strip():[int(n),int(r)] for key,n,r in sql("SELECT ACCOUNT_ID,CREDIT_CENTS,REVISION_NO FROM dbo.CdcPilotAccount")}
def apply(units):
    for unit in units:
        sql("BEGIN TRANSACTION;\n"+";\n".join(s.replace("ZPILOT.CDC_ACCOUNT","dbo.CdcPilotAccount") for s in unit)+";\nCOMMIT")
try:
    docker("run","-d","--network","none","--name",name,"-e","ACCEPT_EULA=Y","-e","MSSQL_PID=Developer","-e","MSSQL_SA_PASSWORD",
           os.getenv("MSSQL_IMAGE","mcr.microsoft.com/mssql/server:2022-latest"))
    for attempt in range(50):
        try:
            sql("SELECT 1")
            break
        except RuntimeError:
            if attempt==49: raise
            time.sleep(.5)
    sql((ROOT/"target.sql").read_text())
    sql("INSERT dbo.CdcPilotAccount VALUES ('A',1000,0),('B',2000,0)")
    anchor = int(sql("SELECT MAX(OBSERVED_ID) FROM dbo.CdcPilotObservation")[0][0])
    first = check("initial",INITIAL,rows(),anchor,[])
    apply(BEFORE)
    with TemporaryDirectory() as folder:
        proof = Path(folder)/"recorded-output.txt"
        proof.write_text("Stop: P002\nResume: P002\nEnd: P004")
        stop = vendor_evidence(proof,"P002")
        checkpoint = check("stopped",STOPPED,rows(),anchor,obs(anchor),first,stop)
        sql("BEGIN TRANSACTION; INSERT dbo.CdcPilotAccount VALUES ('ROLLBACK',999,9); ROLLBACK")
        assert rows() == STOPPED
        apply(AFTER)
        result = check("final",FINAL,rows(),anchor,obs(anchor),checkpoint,vendor_evidence(proof,"P004"),stop)
        assert result["units"] == 4
        damaged = obs(anchor)
        damaged[3][1] += 10000
        try:
            check("final",FINAL,rows(),anchor,damaged,checkpoint,vendor_evidence(proof,"P004"),stop)
        except ValueError:
            pass
        else:
            raise AssertionError("Split transaction accepted.")
        try:
            check("final",FINAL,rows(),anchor,obs(anchor),checkpoint,stop,vendor_evidence(proof,"P004"))
        except ValueError:
            pass
        else:
            raise AssertionError("Wrong resume position accepted.")
    print("Real SQL target observed four complete source units, rollback exclusion, interrupt and restart position evidence.")
finally:
    subprocess.run(["docker","rm","-f","-v",name],capture_output=True)
