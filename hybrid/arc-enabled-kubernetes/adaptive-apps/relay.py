"""Forward edge outbox entries and acknowledge only exact durable receipts."""
import argparse
import hashlib
import json
from urllib.error import HTTPError
from urllib.request import Request, urlopen


def request(url, path, data=None):
    body = json.dumps(data).encode() if data is not None else None
    req = Request(url.rstrip("/") + path, data=body, headers={"Content-Type":"application/json"})
    try:
        with urlopen(req,timeout=8) as response:
            return response.status,json.load(response)
    except HTTPError as error:
        return error.code,json.load(error)


def sync(edge, connected):
    code,pending = request(edge,"/outbox")
    if code != 200:
        raise RuntimeError("Edge outbox unavailable")
    pending = {row["event"]:row for row in pending}
    sent, conflicts = [], {}
    # Process predecessors first even when reconnecting with several queued mutations of one order.
    while pending:
        ready = [event for event,row in pending.items() if row["previous"] not in pending]
        if not ready:
            raise ValueError("Outbox contains a dependency cycle")
        for event in ready:
            row = pending.pop(event)
            if row["previous"] in conflicts:
                conflicts[event] = "predecessor_conflict"
                continue
            status,receipt = request(connected,"/imports",row)
            if status == 409:
                conflicts[event] = receipt["result"]
                continue
            digest = hashlib.sha256(json.dumps(row,sort_keys=True,separators=(",",":")).encode()).hexdigest()
            if status != 200 or receipt.get("result") not in ("applied","duplicate") or receipt.get("event") != event or receipt.get("digest") != digest:
                raise RuntimeError("Connected site did not return a matching durable receipt")
            if request(edge,"/ack",{"event":event,"digest":digest})[0] != 200:
                raise RuntimeError("Edge acknowledgement failed")
            sent.append(event)
    return {"forwarded":sent,"conflicts":conflicts}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("edge")
    parser.add_argument("connected")
    args = parser.parse_args()
    report = sync(args.edge,args.connected)
    print(json.dumps(report,indent=2))
    raise SystemExit(bool(report["conflicts"]))
