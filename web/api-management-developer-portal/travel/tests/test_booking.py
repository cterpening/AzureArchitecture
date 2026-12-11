"""Send real HTTP bookings through the APIM C# transformations to a local SOAP service."""
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import socket
import subprocess
import tempfile
import threading
import time
import unittest
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen
import xml.etree.ElementTree as ET


SOAP = "{http://schemas.xmlsoap.org/soap/envelope/}"
TRAVEL = "{urn:contoso:travel:booking:v1}"


class Legacy(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        assert self.path == "/BookingService.svc"
        assert self.headers["SOAPAction"] == '"urn:contoso:travel:SubmitBooking"'
        assert self.headers["Content-Type"].startswith("text/xml")
        self.server.seen_headers = dict(self.headers)
        doc = ET.fromstring(self.rfile.read(int(self.headers["Content-Length"])))
        operation = doc.find(f"{SOAP}Body/{TRAVEL}SubmitBooking")
        record = {node.tag.removeprefix(TRAVEL): node.text for node in operation}
        self.server.calls.append(record)
        reference = record["ClientReference"]
        self.send_response(503 if reference == "SERVICE-DOWN" else 200)
        self.send_header("Content-Type", "text/xml")
        self.end_headers()
        envelope = ET.Element(SOAP + "Envelope")
        body = ET.SubElement(envelope, SOAP + "Body")
        if reference == "SOAP-FAULT":
            ET.SubElement(body, SOAP + "Fault").text = "Internal SOAP diagnostic"
        elif reference == "MALFORMED":
            self.wfile.write(b"<broken>")
            return
        else:
            result = ET.SubElement(body, TRAVEL + "SubmitBookingResponse")
            for name, value in {"ClientReference": "OTHER" if reference == "WRONG-ID" else reference,
                                "Locator": "CNF-607", "Currency": "USD", "TotalCents": "45990"}.items():
                ET.SubElement(result, TRAVEL + name).text = value
        self.wfile.write(ET.tostring(envelope))


class Booking(unittest.TestCase):
    def test_book_and_handle_failures(self):
        with ThreadingHTTPServer(("localhost", 0), Legacy) as legacy, tempfile.TemporaryFile(mode="w+", encoding="utf-8") as log:
            legacy.calls = []
            thread = threading.Thread(target=legacy.serve_forever, daemon=True)
            thread.start()
            with socket.socket() as free:
                free.bind(("127.0.0.1", 0))
                port = free.getsockname()[1]
            worker = subprocess.Popen(["pwsh", "-NoProfile", "-File", str(Path(__file__).with_name("gateway.ps1")), "-Port", str(port),
                                       "-LegacyUrl", f"http://localhost:{legacy.server_port}/BookingService.svc"], stdout=log, stderr=log)
            try:
                def submit(payload, path="/travel/v1/bookings"):
                    req = Request(f"http://localhost:{port}" + path, data=json.dumps(payload).encode(),
                                  headers={"Content-Type": "application/json", "Ocp-Apim-Subscription-Key": "fixture-client-key"})
                    try:
                        answer = urlopen(req, timeout=5)
                    except HTTPError as error:
                        answer = error
                    with answer:
                        return answer.status, answer.read()
                for _ in range(100):
                    if worker.poll() is not None:
                        log.seek(0)
                        self.fail(log.read())
                    try:
                        submit({}, "/readiness")
                        break
                    except URLError:
                        time.sleep(.15)
                order = {"bookingId": "TRIP-42", "origin": "JFK", "destination": "LHR", "departureDate": "2027-03-21", "passengers": 2}
                status, data = submit(order)
                self.assertEqual(status, 200)
                self.assertEqual(json.loads(data), {"bookingId": "TRIP-42", "confirmation": "CNF-607", "totalCents": 45990, "currency": "USD"})
                self.assertEqual(legacy.calls, [{"ClientReference": "TRIP-42", "FromAirport": "JFK", "ToAirport": "LHR",
                                                "Departure": "2027-03-21", "NumberOfTravellers": "2"}])
                self.assertNotIn("Ocp-Apim-Subscription-Key", legacy.seen_headers)
                for change in [{"origin": "LHR"}, {"passengers": 0}, {"departureDate": "2027-02-30"}, {"bookingId": "bad id"}]:
                    self.assertEqual(submit(dict(order, **change))[0], 400)
                self.assertEqual(submit(order, "/travel/v2/bookings")[0], 404)
                self.assertEqual(len(legacy.calls), 1)
                for identity in ("SOAP-FAULT", "MALFORMED", "WRONG-ID", "SERVICE-DOWN"):
                    self.assertEqual(submit(dict(order, bookingId=identity)), (502, b""))
                self.assertEqual(len(legacy.calls), 5)
            finally:
                worker.terminate()
                worker.wait(timeout=10)
                legacy.shutdown()
                thread.join()


if __name__ == "__main__":
    unittest.main()
