import json
from pathlib import Path
from tempfile import TemporaryDirectory
import sys

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from broker import broker
from capture import consume
from qlik.message import parse
from store import State


def message(op,key,cents,seq=None,before=None):
    data={"schema":"ZPILOT","table":"CDC_ACCOUNT","headers":{"operation":op},"data":{"ACCOUNT_ID":key,"CREDIT_CENTS":cents}}
    if seq is not None:
        data["headers"].update(changeSequence=str(seq),transactionId="TX"+str(seq),transactionLastEvent=True,transactionEventCounter=1)
    if before is not None: data["beforeData"]={"ACCOUNT_ID":key,"CREDIT_CENTS":before}
    return json.dumps(data,separators=(",",":")).encode()

topic="qlik-pilot"
with TemporaryDirectory() as temp, broker(topic) as (publish,new_reader):
    file=Path(temp)/"state.db"
    binding="pilot/R1/test-generation/qlik-pilot"
    state=State(file,binding)
    first=message("REFRESH","A",1000)
    publish([first,message("REFRESH","B",2000)])
    reader=new_reader()
    try: assert consume(reader,topic,state,parse,1)["accounts"]=={"A":1000,"B":2000}
    finally: reader.close()
    state.db.close()
    change=message("UPDATE","A",1125,101,1000)
    publish([change,change,message("INSERT","C",25,102),message("DELETE","C",25,103)])
    state=State(file,binding)
    reader=new_reader()
    try: assert consume(reader,topic,state,parse,5)=={"nextOffset":6,"accounts":{"A":1125,"B":2000}}
    finally: reader.close()
    assert state.apply(0,first,parse)=="broker-replay"
    try: state.apply(6,message("UPDATE","A",777,101,1000),parse)
    except ValueError: pass
    else: raise AssertionError("Conflicting source replay accepted")
    assert state.next==6 and state.accounts()=={"A":1125,"B":2000}
    state.db.close()
print("Apache Kafka and persistent Qlik evidence verified full load, target interruption, CDC update/insert/delete, source replay and amount conflict.")
