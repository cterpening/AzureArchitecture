"""Run the deployed order contract against an AMQP Service Bus emulator and loopback HTTP services."""
import argparse
from contextlib import closing
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import socket
import sqlite3
import subprocess
import tempfile
import threading
import time
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4

from azure.servicebus import ServiceBusClient, ServiceBusMessage, ServiceBusSubQueue
from jsonschema import ValidationError, validate
from workflow_runner import Workflow, request


BASE = Path(__file__).resolve().parents[1]
API = json.loads((BASE / "api.json").read_text())
SCHEMA = API["components"]["schemas"]["Order"]
DEFINITION = json.loads((BASE / "workflow.json").read_text())


def free_port():
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def create_queue(port, namespace):
    body = ('<entry xmlns="http://www.w3.org/2005/Atom"><content type="application/xml">'
            '<QueueDescription xmlns="http://schemas.microsoft.com/netservices/2010/10/servicebus/connect">'
            '<LockDuration>PT1M</LockDuration><MaxDeliveryCount>5</MaxDeliveryCount>'
            '</QueueDescription></content></entry>').encode()
    req = Request(f"http://127.0.0.1:{port}/orders?api-version=2021-05", data=body, method="PUT", headers={
        "Authorization": f"SharedAccessSignature sr=localhost&sig=x&se=1&skn={namespace}",
        "Content-Type": "application/atom+xml;type=entry;charset=utf-8"})
    for attempt in range(80):
        try:
            with urlopen(req, timeout=2) as response:
                assert response.status in (200, 201)
            return
        except HTTPError:
            raise
        except OSError:
            if attempt == 79:
                raise
            time.sleep(.25)


class Services(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def answer(self, status, payload=None, extra=None):
        self.send_response(status)
        for header, value in (extra or {}).items():
            self.send_header(header, value)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        if payload is not None:
            self.wfile.write(json.dumps(payload).encode())

    def dispatch(self):
        state = self.server
        size = int(self.headers.get("Content-Length", 0))
        body = json.loads(self.rfile.read(size)) if size else None
        if self.path == "/enterprise/orders" and self.command == "POST":
            try:
                validate(body, SCHEMA)
            except ValidationError:
                return self.answer(400)
            state.sender.send_messages(ServiceBusMessage(json.dumps(body), message_id=body["orderId"], content_type="application/json"))
            return self.answer(202)
        if self.path == "/orders/messages/head?timeout=2" and self.command == "POST":
            messages = state.receiver.receive_messages(max_message_count=1, max_wait_time=1)
            if not messages:
                return self.answer(204)
            message = messages[0]
            locked = "/locks/" + str(message.lock_token)
            state.locked[locked] = message
            return self.answer(201, json.loads(str(message)), {"Location": state.url + locked})
        if self.path in state.locked and self.command in ("PUT", "DELETE"):
            message = state.locked.pop(self.path)
            if self.command == "PUT":
                state.receiver.abandon_message(message)
            elif state.drop_settlement:
                state.drop_settlement = False
                state.locked[self.path] = message
                return self.answer(503)
            else:
                state.receiver.complete_message(message)
            return self.answer(200)
        if self.path == "/fulfilments" and self.command == "PUT":
            if state.backend_down:
                return self.answer(503)
            if self.headers["Idempotency-Key"] != body["orderId"]:
                return self.answer(400)
            with closing(sqlite3.connect(state.ledger)) as db, db:
                content = json.dumps(body, sort_keys=True)
                old = db.execute("SELECT body,receipt FROM orders WHERE id=?", (body["orderId"],)).fetchone()
                if old:
                    return self.answer(200, json.loads(old[1])) if old[0] == content else self.answer(409)
                receipt = {"orderId": body["orderId"], "receiptId": str(uuid4()), "completedAt": datetime.now(timezone.utc).isoformat()}
                db.execute("INSERT INTO orders VALUES(?,?,?)", (body["orderId"], content, json.dumps(receipt)))
            return self.answer(201, receipt)
        if self.path == "/api/events" and self.command == "POST":
            if state.sink_down:
                return self.answer(503)
            [event] = body
            assert event["eventType"] == "Enterprise.OrderCompleted" and event["subject"] == "orders/" + event["id"]
            state.deliveries.append(event)
            with closing(sqlite3.connect(state.ledger)) as db, db:
                db.execute("INSERT OR IGNORE INTO events VALUES(?,?)", (event["id"], json.dumps(event, sort_keys=True)))
            return self.answer(200)
        self.answer(404)

    do_POST = do_PUT = do_DELETE = dispatch


def drill(client, folder):
    with client.get_queue_sender("orders") as sender, client.get_queue_receiver("orders") as receiver:
        with ThreadingHTTPServer(("127.0.0.1", 0), Services) as server:
            server.url = f"http://127.0.0.1:{server.server_port}"
            server.sender, server.receiver = sender, receiver
            server.locked, server.deliveries = {}, []
            server.backend_down = server.sink_down = server.drop_settlement = False
            server.ledger = str(folder / "ledger.sqlite")
            with closing(sqlite3.connect(server.ledger)) as db, db:
                db.executescript("CREATE TABLE orders(id TEXT PRIMARY KEY,body TEXT,receipt TEXT); CREATE TABLE events(id TEXT PRIMARY KEY,body TEXT);")
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                params = {"peekUrl": server.url + "/orders/messages/head?timeout=2", "eventUrl": server.url + "/api/events",
                          "backendUrl": server.url + "/fulfilments", "backendAudience": "test", "orderSchema": SCHEMA}
                def tick():
                    run = Workflow(DEFINITION, params)
                    run.run(DEFINITION["actions"])
                    return run.states
                submit = server.url + "/enterprise/orders"
                order = {"orderId": "order-17", "sku": "P-100", "quantity": 3}
                assert request("POST", submit, dict(order, quantity=-1))["statusCode"] == 400
                assert request("POST", submit, order)["statusCode"] == 202
                server.backend_down = True
                assert tick()["Abandon_order"] == "Succeeded" and not server.deliveries
                server.backend_down = False
                server.sink_down = True
                assert tick()["Abandon_order"] == "Succeeded" and not server.deliveries
                server.sink_down = False
                assert tick()["Complete_order"] == "Succeeded"
                assert request("POST", submit, order)["statusCode"] == 202
                server.drop_settlement = True
                assert tick()["Abandon_order"] == "Succeeded"
                assert tick()["Complete_order"] == "Succeeded"
                assert len(server.deliveries) == 3 and all(e == server.deliveries[0] for e in server.deliveries)
                assert request("POST", submit, dict(order, quantity=7))["statusCode"] == 202
                abandoned = 0
                for _ in range(6):
                    states = tick()
                    if "Apply_order" not in states:
                        break
                    assert states["Abandon_order"] == "Succeeded"
                    abandoned += 1
                assert abandoned >= 2
                with client.get_queue_receiver("orders", sub_queue=ServiceBusSubQueue.DEAD_LETTER) as dead:
                    [message] = dead.receive_messages(max_message_count=1, max_wait_time=5)
                    assert message.message_id == order["orderId"]
                    dead.complete_message(message)
                assert "Apply_order" not in tick()
                with closing(sqlite3.connect(server.ledger)) as db:
                    assert db.execute("SELECT COUNT(*) FROM orders").fetchone() == (1,)
                    assert db.execute("SELECT COUNT(*) FROM events").fetchone() == (1,)
            finally:
                server.shutdown()
                thread.join()
    print("Order delivered through AMQP. Three identical completion deliveries, one fulfilment, one consumer row and one conflicting order dead-lettered.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--emulator", nargs="+", default=["almost-servicebus"], help="Executable or dotnet <path to AlmostServiceBus.Host.dll>")
    args = parser.parse_args()
    port = free_port()
    namespace = "orders" + uuid4().hex
    with tempfile.TemporaryDirectory() as directory:
        folder = Path(directory)
        with (folder / "emulator.log").open("w+", encoding="utf-8", errors="replace") as log:
            process = subprocess.Popen([*args.emulator, "--Port", str(port), "--AdminPort", str(free_port()), "--DashboardPort", "0"],
                                       cwd=folder, stdout=log, stderr=subprocess.STDOUT)
            try:
                create_queue(port, namespace)
                connection = f"Endpoint=sb://127.0.0.1:{port};SharedAccessKeyName={namespace};SharedAccessKey=emulator;UseDevelopmentEmulator=true"
                with ServiceBusClient.from_connection_string(connection, retry_total=0) as client:
                    drill(client, folder)
            except Exception:
                log.flush()
                log.seek(0)
                print(log.read()[-1800:])
                raise
            finally:
                process.terminate()
                process.wait(timeout=15)


if __name__ == "__main__":
    main()
