"""Portable field-service dispatch with a durable local outbox and optimistic reconciliation."""
import hashlib
import json
import os
import re
from uuid import UUID

import redis

store = redis.Redis(host=os.environ["CONNECTION_REDIS_HOST"], port=int(os.getenv("CONNECTION_REDIS_PORT","6379")),
                    password=os.getenv("CONNECTION_REDIS_PASSWORD") or None,
                    ssl=os.getenv("JOURNAL_TLS","true").lower() == "true",
                    decode_responses=True, socket_timeout=3, socket_connect_timeout=3)
WRITE = store.register_script("""
local receipt=redis.call('GET',KEYS[1])
if receipt then
    if receipt == ARGV[1] then return 'duplicate' else return 'identity_conflict' end
end
local head=redis.call('HGET',KEYS[2],'event') or ''
if head ~= ARGV[2] then return 'revision_conflict' end
redis.call('SET',KEYS[1],ARGV[1])
redis.call('HSET',KEYS[2],'event',ARGV[3],'status',ARGV[4])
if ARGV[5] == 'local' then redis.call('HSET',KEYS[3],ARGV[3],ARGV[6]) end
return 'applied'
""")
ACK = store.register_script("""
if redis.call('GET',KEYS[1]) ~= ARGV[1] then return 0 end
return redis.call('HDEL',KEYS[2],ARGV[2])
""")


def event(data):
    if not isinstance(data,dict) or set(data) != {"event","previous","order","status"}:
        raise ValueError("Expected event, previous, order and status")
    for key in ("event","previous"):
        if key == "previous" and data[key] == "":
            continue
        if not isinstance(data[key],str) or str(UUID(data[key])) != data[key]:
            raise ValueError("Use canonical UUIDs")
    if not isinstance(data["order"],str) or not re.fullmatch(r"[A-Z0-9-]{1,32}",data["order"]):
        raise ValueError("Invalid order")
    if data["status"] not in ("scheduled","arrived","complete"):
        raise ValueError("Invalid status")
    raw = json.dumps(data,sort_keys=True,separators=(",",":"))
    return raw, hashlib.sha256(raw.encode()).hexdigest()


def read_input(environ):
    length = int(environ.get("CONTENT_LENGTH") or 0)
    if not 0 < length <= 2048:
        raise ValueError("Invalid body size")
    return json.loads(environ["wsgi.input"].read(length))


def dispatch(environ):
    path, method = environ["PATH_INFO"], environ["REQUEST_METHOD"]
    if path == "/health" and method == "GET":
        return 200, {"ready":bool(store.ping())}
    if path.startswith("/orders/") and method == "GET":
        order = path.removeprefix("/orders/")
        if not re.fullmatch(r"[A-Z0-9-]{1,32}", order):
            raise ValueError("Invalid order")
        head = store.hgetall("dispatch:order:" + order)
        return (200,head) if head else (404,{})
    if path == "/outbox" and method == "GET":
        return 200, [json.loads(value) for _,value in sorted(store.hgetall("dispatch:pending").items())]
    if path in ("/events","/imports") and method == "POST":
        data = read_input(environ)
        raw, digest = event(data)
        outcome = WRITE(keys=["dispatch:event:"+data["event"],"dispatch:order:"+data["order"],"dispatch:pending"],
                        args=[digest,data["previous"],data["event"],data["status"],"local" if path == "/events" else "import",raw])
        return (409 if outcome.endswith("conflict") else 200), {"result":outcome,"event":data["event"],"digest":digest}
    if path == "/ack" and method == "POST":
        data = read_input(environ)
        if not isinstance(data,dict) or set(data) != {"event","digest"} or str(UUID(data["event"])) != data["event"] or not re.fullmatch(r"[0-9a-f]{64}",data["digest"]):
            raise ValueError("Invalid acknowledgement")
        removed = ACK(keys=["dispatch:event:"+data["event"],"dispatch:pending"],args=[data["digest"],data["event"]])
        return 200, {"acknowledged":bool(removed)}
    return 404, {}


def application(environ,start_response):
    try:
        status, data = dispatch(environ)
    except (ValueError,TypeError,AttributeError):
        status, data = 400, {"error":"Invalid request"}
    except redis.RedisError:
        status, data = 503, {"error":"Journal unavailable"}
    body = json.dumps(data).encode()
    codes = {200:"OK",400:"Bad Request",404:"Not Found",409:"Conflict",503:"Service Unavailable"}
    start_response(f"{status} {codes[status]}",[("Content-Type","application/json"),("Content-Length",str(len(body)))])
    return [body]
