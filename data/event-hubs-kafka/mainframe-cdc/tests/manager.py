from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import json
import sys
import threading
from urllib.parse import urlparse, parse_qs
import requests

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from qlik.manager import Manager

state={"imported":False,"state":"STOPPED"}
class Qem(BaseHTTPRequestHandler):
    def log_message(self,*args): pass
    def send(self,code,data,session=False):
        body=json.dumps(data).encode(); self.send_response(code)
        if session: self.send_header("EnterpriseManager.APISessionID","test-session")
        self.send_header("Content-Length",str(len(body))); self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        if self.path=="/login":
            assert self.headers["Authorization"].startswith("Basic ")
            return self.send(200,{},True)
        assert self.headers["EnterpriseManager.APISessionID"]=="test-session"
        if self.path=="/logout": return self.send(200,{})
        assert self.path=="/servers/R1/tasks/pilot-accounts"
        if not state["imported"]:
            code, error = state.get("missing", (500, "AEM_TASK_NOT_FOUND"))
            return self.send(code, {"error_code": error})
        return self.send(200,{"state":state["state"],"source_endpoint":{"name":"db2"},"target_endpoint":{"name":"eventhub"}})
    def do_POST(self):
        assert self.headers["EnterpriseManager.APISessionID"]=="test-session"
        q=parse_qs(urlparse(self.path).query)
        if q["action"]==["import"]:
            body=json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            definition=body["cmd.replication_definition"]
            assert set(definition)=={"tasks"} and definition["tasks"][0]["task"]["name"]=="pilot-accounts"
            state["imported"]=True
        elif q["action"]==["run"]:
            assert q["option"]==["RESUME_PROCESSING"]; state["state"]="RUNNING"
        else:
            assert q["action"]==["stop"]; state["state"]="STOPPED"
        self.send(200,{})
server=ThreadingHTTPServer(("127.0.0.1",0),Qem)
thread=threading.Thread(target=server.serve_forever,daemon=True); thread.start()
try:
    task={"task":{"name":"template","source_name":"db2","target_names":["eventhub"]},
          "source":{"rep_source":{"database_name":"db2"},"source_tables":{"explicit_included_tables":[{"owner":"ZPILOT","name":"CDC_ACCOUNT"}]}},
          "targets":[{"rep_target":{"database_name":"eventhub"}}]}
    export={"cmd.replication_definition":{"tasks":[task],"databases":[{"name":"should-never-be-imported"}]}}
    with requests.Session() as session:
        manager=Manager(session,f"http://127.0.0.1:{server.server_port}","R1","pilot-accounts","db2","eventhub")
        manager.login("pilot","test")
        for code, error in ((404, "AEM_SERVER_NOT_FOUND"), (500, "AEM_SERVER_NOT_FOUND"), (403, "UNAUTHORIZED")):
            state["missing"] = (code, error)
            try:
                manager.execute("import", export)
            except requests.HTTPError:
                pass
            else:
                raise AssertionError("An ambiguous failed lookup allowed a task import")
            assert not state["imported"]
        state.pop("missing")
        assert manager.execute("import",export)["state"]=="STOPPED"
        assert manager.execute("resume")["state"]=="RUNNING" and manager.execute("stop")["state"]=="STOPPED"
        try: manager.execute("import",export)
        except ValueError: pass
        else: raise AssertionError("Replaced existing task")
        manager.logout()
finally:
    server.shutdown();server.server_close()
print("Verified Qlik Enterprise Manager session, endpoint-free import, stop, guarded resume and existing-task protection.")
