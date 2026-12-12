"""Import an endpoint-free pilot task or control its existing Qlik Enterprise Manager session."""
import argparse
from copy import deepcopy
import json
import os
from pathlib import Path
import re
from urllib.parse import quote

import requests


def task_export(export, name, source, target):
    result=deepcopy(export)
    tasks=result["cmd.replication_definition"]["tasks"]
    if len(tasks)!=1:
        raise ValueError("Export exactly one template from the installed Qlik release.")
    task=tasks[0]
    if (task["task"]["source_name"] != source or task["task"]["target_names"] != [target]
            or task["source"]["rep_source"]["database_name"] != source
            or len(task["targets"]) != 1 or task["targets"][0]["rep_target"]["database_name"] != target):
        raise ValueError("Qlik export source and target must match the dedicated pilot endpoints.")
    included=task["source"]["source_tables"]
    if ([(x["owner"],x["name"]) for x in included["explicit_included_tables"]] != [("ZPILOT","CDC_ACCOUNT")]
            or any("pattern" in k.lower() and included[k] for k in included)):
        raise ValueError("The Qlik template must select only ZPILOT.CDC_ACCOUNT.")
    task["task"]["name"]=name
    result["name"]=name
    result["cmd.replication_definition"]={"tasks":[task]}
    return result


class Manager:
    def __init__(self, session, root, server, task, source, target):
        if not re.fullmatch("pilot-[a-z0-9-]{1,50}",task):
            raise ValueError("Select a dedicated pilot-prefixed task.")
        self.session,self.root,self.source,self.target=session,root.rstrip("/"),source,target
        self.name=task
        self.path="/servers/"+quote(server,safe="")+"/tasks/"+quote(task,safe="")

    def request(self,method,path,**kw):
        return self.session.request(method,self.root+path,timeout=90,allow_redirects=False,**kw)
    def login(self,user,password):
        response=self.request("GET","/login",auth=(user,password))
        response.raise_for_status()
        self.session.headers["EnterpriseManager.APISessionID"]=response.headers["EnterpriseManager.APISessionID"]
    def logout(self):
        self.request("GET","/logout").raise_for_status()

    def execute(self, action, template=None):
        response=self.request("GET",self.path)
        if action=="import":
            if response.ok:
                raise ValueError("The selected task already exists. Choose a fresh pilot name.")
            if response.status_code != 500:
                response.raise_for_status()
            try:
                info = response.json()
            except requests.exceptions.JSONDecodeError:
                response.raise_for_status()
            if not isinstance(info, dict) or info.get("error_code") != "AEM_TASK_NOT_FOUND":
                response.raise_for_status()
            payload=task_export(template,self.name,self.source,self.target)
            self.request("POST",self.path,params={"action":"import"},json=payload).raise_for_status()
            response=self.request("GET",self.path)
        response.raise_for_status()
        details=response.json()
        if details["source_endpoint"]["name"]!=self.source or details["target_endpoint"]["name"]!=self.target:
            raise ValueError("Existing Qlik task is bound to different endpoints.")
        if action in {"stop","resume"}:
            desired="STOPPED" if action=="stop" else "RUNNING"
            if details["state"]!=desired:
                params={"action":"stop" if action=="stop" else "run","timeout":"60"}
                if action=="resume":
                    params["option"]="RESUME_PROCESSING"
                self.request("POST",self.path,params=params).raise_for_status()
                response=self.request("GET",self.path)
                response.raise_for_status()
                details=response.json()
                if details["state"]!=desired:
                    raise RuntimeError("Qlik has not reached the requested pilot state: "+str(details["state"]))
        return {"task":self.name,"source":self.source,"target":self.target,"state":details["state"]}


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action",choices=["import","status","stop","resume"])
    parser.add_argument("origin")
    parser.add_argument("server")
    parser.add_argument("task")
    parser.add_argument("source")
    parser.add_argument("target")
    parser.add_argument("--template",type=Path)
    args=parser.parse_args()
    if not re.fullmatch(r"https://[A-Za-z0-9.-]+(?::[0-9]+)?",args.origin) or args.action=="import" and not args.template:
        parser.error("Supply an HTTPS origin and a reviewed export for import.")
    with requests.Session() as session:
        manager=Manager(session,args.origin+"/attunityenterprisemanager/api/v1",args.server,args.task,args.source,args.target)
        manager.login(os.environ["AEM_USER"],os.environ["AEM_PASSWORD"])
        try:
            template=json.loads(args.template.read_text(encoding="utf-8-sig")) if args.template else None
            print(json.dumps(manager.execute(args.action,template)))
        finally:
            manager.logout()
