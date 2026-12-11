"""Check extraction routing, resumable mapping, immutable review and durable source links."""
import io
import json
from pathlib import Path
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
import unittest
import uuid
import wave

from azure.core.exceptions import ResourceExistsError
from azure.cosmos import exceptions
import requests

from test_images import EmulatorCase, foundry_fixture
from intake import Intake, SCHEMA, approve
from processing import CosmosIndex


def service_pdf():
    # A complete one-page PDF with the service request rendered using built-in Helvetica.
    stream = b"BT /F1 11 Tf 30 70 Td (Repair 71: Lamp broken. Replace the bulb.) Tj ET"
    objs = [b"<< /Type /Catalog /Pages 2 0 R >>",
            b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 100] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
            b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
            b"<< /Length " + str(len(stream)).encode() + b" >>\nstream\n" + stream + b"\nendstream"]
    out = io.BytesIO(b"%PDF-1.7\n")
    out.seek(0, io.SEEK_END)
    offsets = [0]
    for n, obj in enumerate(objs, 1):
        offsets.append(out.tell())
        out.write(f"{n} 0 obj\n".encode() + obj + b"\nendobj\n")
    xref = out.tell()
    out.write(b"xref\n0 6\n0000000000 65535 f \n")
    for offset in offsets[1:]:
        out.write(f"{offset:010} 00000 n \n".encode())
    out.write(f"trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF".encode())
    return out.getvalue()


class IntakeTest(EmulatorCase):
    def test_document_and_speech_resume_and_review(self):
        try:
            self.storage.create_container("content-results")
        except ResourceExistsError:
            pass
        received, prompts = [], []
        document = service_pdf()
        audio = Path(__file__).with_name("intake.wav").read_bytes()
        with wave.open(io.BytesIO(audio), "rb") as clip:
            self.assertGreater(clip.getnframes() / clip.getframerate(), 2)
        doc_text = "Repair 71: Lamp broken. Replace the bulb."
        audio_text = "Repair request seven two. The cooler is leaking. Schedule a repair."
        results = [(200, {"status": "Succeeded", "result": {"contents": [{"kind": "document", "markdown": doc_text}]}}),
                   (200, {"status": "Succeeded", "result": {"contents": [{"kind": "audio", "transcriptPhrases": [{"text": audio_text}]}]}})]

        class MappingAPI(BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass

            def do_POST(self):
                assert self.path == "/openai/v1/chat/completions"
                assert self.headers["Authorization"] == "Bearer local-fixture"
                body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
                assert body["model"] == "service-intake"
                assert body["response_format"]["json_schema"] == {"name": "service_intake", "strict": True, "schema": SCHEMA}
                text = body["messages"][-1]["content"]
                prompts.append(text)
                if len(prompts) == 1:
                    self.send_response(503)
                    self.end_headers()
                    return
                mapped = ({"reference": "71", "issue": "Lamp broken", "requestedAction": "Replace bulb", "confidence": 0.96}
                          if text == doc_text else {"reference": "", "issue": "Cooler leaks", "requestedAction": "Repair", "confidence": 0.61})
                self.send_response(200)
                self.end_headers()
                self.wfile.write(json.dumps({"choices": [{"finish_reason": "stop", "message":
                                                        {"content": json.dumps(mapped)}}]}).encode())

        with ThreadingHTTPServer(("127.0.0.1", 0), MappingAPI) as endpoint, foundry_fixture(received, results) as ai:
            thread = Thread(target=endpoint.serve_forever, daemon=True)
            thread.start()
            self.addCleanup(thread.join)
            self.addCleanup(endpoint.shutdown)
            intake = Intake(self.storage, f"http://127.0.0.1:{endpoint.server_port}", "service-intake", lambda: "local-fixture")
            pdf = self.upload(uuid.uuid4().hex + ".pdf", document, "application/pdf")
            wav = self.upload(uuid.uuid4().hex + ".wav", audio, "audio/wav")
            for event in (pdf, wav):
                self.addCleanup(self.input.delete_blob, event["subject"].split("/")[-1])
            with self.assertRaises(requests.HTTPError):
                self.deliver(pdf, ai, intake=intake)
            self.assertEqual(self.record(pdf)["state"], "extracted")
            self.deliver(pdf, ai, intake=intake)
            self.deliver(wav, ai, intake=intake)
            indexed, pending = self.record(pdf), self.record(wav)
            self.assertEqual((indexed["state"], indexed["metadata"]["reference"]), ("indexed", "71"))
            self.assertEqual((pending["state"], pending["metadata"]["confidence"]), ("needs_review", 0.61))
            for row, event in ((indexed, pdf), (pending, wav)):
                for field in ("extraction", "mappingArtifact"):
                    self.addCleanup(intake.artifacts.delete_blob, row[field])
                output = intake.read(row["mappingArtifact"])
                self.assertEqual(output["source"]["etag"], event["data"]["eTag"])
                self.assertEqual(output["source"]["eventId"], event["id"])
                self.assertEqual(output["mapping"], row["metadata"])
            corrected = {"reference": "72", "issue": "Cooler leaks", "requestedAction": "Schedule repair"}
            reviewed = approve(CosmosIndex(self.catalog), pending, corrected, "operator-001", "Confirmed from recording.")
            self.assertEqual(reviewed["modelMapping"]["reference"], "")
            self.assertEqual(reviewed["review"]["operator"], "operator-001")
            with self.assertRaises(exceptions.CosmosAccessConditionFailedError):
                approve(CosmosIndex(self.catalog), pending, corrected, "operator-002", "Stale review")
            self.deliver(wav, ai, intake=intake)
            self.assertEqual(self.record(wav)["_etag"], reviewed["_etag"])
            self.assertEqual(self.record(wav)["metadata"]["reference"], "72")
            endpoint.shutdown()
        self.assertEqual(prompts, [doc_text, doc_text, audio_text])
        self.assertEqual(received, [("prebuilt-layout", document), ("prebuilt-audioSearch", audio)])


if __name__ == "__main__":
    unittest.main()
