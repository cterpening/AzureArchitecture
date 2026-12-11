"""Exercise the packaged object flow, word coordinates and actual HTTP Function implementation."""
import argparse
import csv
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO, StringIO
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
from urllib.request import Request, urlopen
from zipfile import ZipFile

import azure.functions as func
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "matcher"))
from function_app import match_objects
from geometry import match
from objects import DI, render_objects
from package import FILE, pack
from test_flow import Fixture, Run


def label_image():
    image = Image.new("RGB", (1000, 240), "white")
    draw = ImageDraw.Draw(image)
    font = ImageFont.load_default(size=46)
    for position, phrase in [((25, 15), "PUMP P47"), ((540, 15), "VALVE V82"), ((120, 155), "OUTSIDE S99")]:
        draw.text(position, phrase, font=font, fill="black")
    buf = BytesIO()
    image.save(buf, "PNG")
    return buf.getvalue()


def box(label, x, y, w, h, page=1):
    return {"objectName": label, "confidence": .99, "pageNumber": page,
            "boundingBox": {"left": x, "top": y, "width": w, "height": h}}


def word(text, polygon, order=0):
    return {"content": text, "polygon": polygon, "span": {"offset": order, "length": len(text)}}


class Matcher(BaseHTTPRequestHandler):
    def do_POST(self):
        assert self.path == "/api/match" and self.headers["x-functions-key"] == "fixture-key"
        data = self.rfile.read(int(self.headers["Content-Length"]))
        request = func.HttpRequest(method="POST", url="http://localhost/api/match", body=data)
        response = match_objects(request)
        self.send_response(response.status_code)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(response.get_body())

    def log_message(self, *args):
        pass


class ObjectRun(Run):
    def connector(self, action):
        inputs = action["inputs"]
        if action["type"] == "Http":
            resolved = self.value(inputs)
            assert resolved["uri"] == "https://fn-example.azurewebsites.net/api/match" and resolved["method"] == "POST"
            req = Request(self.fixture.local_match, data=json.dumps(resolved["body"]).encode(), headers=resolved["headers"])
            with urlopen(req, timeout=10) as response:
                return json.load(response)
        params, op = self.value(inputs["parameters"]), inputs["host"]["operationId"]
        if op == "aibuilderpredict_objectdetection":
            assert params["recordId"] == self.fixture.model and params["item/requestv2/base64Encoded"] == self.fixture.pages
            return {"responsev2": {"predictionOutput": {"results": self.fixture.boxes}}}
        if op == "PerformUnboundAction":
            assert params == {"actionName": "RetrieveEnvironmentVariableSecretValue", "item/EnvironmentVariableName": "aao_MatchSecret"}
            return {"EnvironmentVariableSecretValue": "fixture-key"}
        if op == "AnalyzeDocumentV40":
            assert params["modelId"] == "prebuilt-read" and params["api-version"] == "2024-11-30"
            assert params["inputFileContent"] == self.fixture.pages
            self.fixture.ocr_calls += 1
            raw = subprocess.run(["docker", "run", "--rm", "-i", self.image_name, "tsv"],
                                 input=params["inputFileContent"], capture_output=True, check=True)
            words = []
            for row in csv.DictReader(StringIO(raw.stdout.decode()), delimiter="\t"):
                if row["level"] != "5" or not row["text"].strip():
                    continue
                x, y, w, h = [int(row[k]) for k in ("left", "top", "width", "height")]
                words.append(word(row["text"], [x, y, x+w, y, x+w, y+h, x, y+h], len(words)*20))
            return {"status": "succeeded", "analyzeResult": {"pages": [
                {"pageNumber": 1, "unit": "pixel", "width": 1000, "height": 240, "words": words}]}}
        return super().connector(action)


def rotated_units():
    ocr = {"status": "succeeded", "analyzeResult": {"pages": [
        {"pageNumber": 1, "width": 8, "height": 10, "angle": 45, "unit": "inch", "words": [
            word("T1", [1,2, 2,1, 3,2, 2,3]), word("outside", [3.5,2, 3.8,2, 3.8,3, 3.5,3], 5)]},
        {"pageNumber": 2, "width": 8, "height": 10, "unit": "inch",
         "words": [word("SECOND", [1,2, 2,1, 3,2, 2,3])]}]}}
    detections = [box("valve", 180, 170, 60, 60), box("corner-only", 100, 100, 15, 15),
                  box("page-two", 180, 170, 60, 60, page=2)]
    request = {"ocr": ocr, "detectorUnit": "pixel", "detections": {"results": detections},
               "detectorPages": {str(n): {"width": 800, "height": 1000, "unit": "pixel"} for n in (1,2)}}
    result = match(request)
    assert [(r["label"],r["text"]) for r in result["matches"]] == [("valve","T1"), ("page-two","SECOND")]
    assert not result["reviewReason"]
    request["detections"]["results"].append(box("same", 180, 170, 60, 60))
    assert match(request)["reviewReason"] == "Ambiguous overlapping objects"
    del request["detectorPages"]
    try:
        match(request)
    except ValueError:
        pass
    else:
        raise AssertionError("Mixed pixel/inch coordinates were accepted without raster dimensions")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--ocr-image", required=True)
    args = cli.parse_args()
    rotated_units()
    server = ThreadingHTTPServer(("127.0.0.1", 0), Matcher)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        site = "https://example.sharepoint.com/sites/plant"
        model = "00000000-0000-0000-0000-000000000011"
        library = "00000000-0000-0000-0000-000000000017"
        flow = render_objects(site, library, model, "https://fn-example.azurewebsites.net/api/match", "aao_MatchSecret", "normalized")
        with tempfile.TemporaryDirectory() as folder:
            archive = Path(folder) / "object.zip"
            pack(archive, site, library, flow)
            with ZipFile(archive) as z:
                packed = json.loads(z.read(FILE))["properties"]
            assert packed["connectionReferences"][DI]["connection"]["connectionReferenceLogicalName"] == "aao_documentread"
            definition = packed["definition"]
        def run(fixture):
            return ObjectRun(definition, fixture, args.ocr_image).run(definition["actions"])
        item = Fixture(label_image(), "plant.png")
        item.model = model
        item.local_match = f"http://127.0.0.1:{server.server_port}/api/match"
        item.boxes = [box("pump", 0, 0, .45, .45), box("valve", .5, 0, .48, .45)]
        assert run(item)
        matches = json.loads(item.fields["OCRMatches"])
        assert [(r["label"],r["text"]) for r in matches] == [("pump", "PUMP P47"), ("valve", "VALVE V82")], matches
        assert item.fields["OCRStatus"] == "Indexed" and "OUTSIDE" not in item.fields["OCRText"]
        assert run(item) and item.ocr_calls == 1
        item.fields["OCRStatus"] = "Retry"
        item.boxes = []
        assert run(item) and item.fields["OCRStatus"] == "NeedsReview" and not item.fields["OCRText"]
    finally:
        server.shutdown()
        server.server_close()
        thread.join()
    print("Two objects indexed only their own words. Outside text, rotated rectangle corners and page-crossing matches were excluded.")
    print("Checked pixel, inch and normalized geometry, explicit raster dimensions, ambiguous overlap and replay.")


if __name__ == "__main__":
    main()
