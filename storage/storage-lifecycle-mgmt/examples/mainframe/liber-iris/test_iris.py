"""Exercise block-level restart with Azurite and compare the independently specified vendor export."""
import base64
from contextlib import ExitStack
import csv
from hashlib import sha256
import os
from pathlib import Path
import secrets
import socket
import subprocess
import sys
from tempfile import TemporaryDirectory
import time

from azure.core.exceptions import ServiceRequestError, ServiceResponseError
from azure.storage.blob import BlobServiceClient
from iris import LRECL, RAW, raw_records, reconcile, stage

with ExitStack() as stack:
    tmp = Path(stack.enter_context(TemporaryDirectory()))
    with socket.socket() as sock:
        sock.bind(("127.0.0.1",0))
        port = sock.getsockname()[1]
    key = base64.b64encode(secrets.token_bytes(64)).decode()
    az = subprocess.Popen(["node",sys.argv[1],"--blobHost","127.0.0.1","--blobPort",str(port),"--location",tmp,"--silent"],
                          env=dict(os.environ, AZURITE_ACCOUNTS="irispilot:"+key),stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    stack.callback(lambda: (az.terminate(),az.wait(timeout=15)))
    client = BlobServiceClient(f"http://127.0.0.1:{port}/irispilot",credential=key,api_version="2023-11-03",retry_total=0)
    for attempt in range(50):
        try:
            container=client.create_container(RAW)
            break
        except (ServiceRequestError,ServiceResponseError):
            if attempt == 49 or az.poll() is not None:
                raise
            time.sleep(.3)
    original = tmp/"accounts.ebc"
    def fb(key, text, packed):
        return (key.ljust(8)+text.ljust(12)).encode("cp037")+bytes.fromhex(packed)
    raw = fb("A0001","MÜLLER","000001275c")+fb("A0002","ÇA VA","000000350d")+fb("A0003","SMITH","000000000f")
    original.write_bytes(raw)
    digest = sha256(raw).hexdigest()
    def stop(n):
        if n==2:
            raise ConnectionError("Lost transfer session")
    try:
        stage(container,original,"PILOT.ACCOUNTS","G0001V00",digest,LRECL,stop)
    except ConnectionError:
        pass
    else:
        raise AssertionError("Missed injected interruption")
    result = stage(container,original,"PILOT.ACCOUNTS","G0001V00",digest,LRECL)
    assert result["newBlocks"] == 1 and result["reusedBlocks"] == 2, result
    assert stage(container,original,"PILOT.ACCOUNTS","G0001V00",digest,LRECL)["newBlocks"] == 0
    csv_path = tmp/"sql.csv"
    csv_path.write_text("ACCOUNT_ID,ACCOUNT_NAME,CREDIT_AMOUNT\nA0002,ÇA VA,-3.50\nA0001,MÜLLER,12.75\nA0003,SMITH,0.00\n",encoding="utf-8")
    assert reconcile(original,csv_path)=={"records":3,"creditMinorUnits":925,"negativeCredits":1}
    csv_path.write_text(csv_path.read_text(encoding="utf-8").replace("MÜLLER","MULLER"),encoding="utf-8")
    try:
        reconcile(original,csv_path)
    except ValueError:
        pass
    else:
        raise AssertionError("Accepted mis-decoded vendor text")
    original.write_bytes(raw[:-1]+b"\xaa")
    try:
        list(raw_records(original))
    except ValueError:
        pass
    else:
        raise AssertionError("Invalid packed decimal digit accepted")
print("LIBER*IRIS oracle verified binary block resume (2 reused, 1 new), replay, CP037 text, signed COMP-3 and row controls.")
