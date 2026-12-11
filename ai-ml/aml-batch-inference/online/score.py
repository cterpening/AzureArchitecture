"""HTTP inference container for a versioned power-meter calibration."""
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import math
import os
from pathlib import Path


def load_model(root, digest):
    files = list({file.resolve() for file in Path(root).rglob("model.json")})
    if len(files) != 1:
        raise ValueError("Expected exactly one mounted model.json")
    data = files[0].read_bytes()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError("Model digest does not match the promoted release")
    model = json.loads(data)
    if model["schema"] != 1 or not model["version"] or not all(math.isfinite(model[k]) for k in ("intercept", "slope")):
        raise ValueError("Invalid calibration model")
    return model


def predict(model, request):
    load = request["loadPercent"]
    if isinstance(load, bool) or not isinstance(load, (float, int)) or not math.isfinite(load) or not 0 <= load <= 100:
        raise ValueError("loadPercent must be a finite number between 0 and 100")
    return {"modelVersion": model["version"], "predictedKw": round(model["intercept"] + load * model["slope"], 4)}


class Handler(BaseHTTPRequestHandler):
    def respond(self, status, value):
        data = json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/live":
            self.respond(200, {"live": True})
        elif self.path == "/ready":
            self.respond(200 if self.server.model else 503, {"ready": self.server.model is not None})
        else:
            self.respond(404, {})

    def do_POST(self):
        if self.path != "/score":
            return self.respond(404, {})
        if not self.server.model:
            return self.respond(503, {"error": "model is unavailable"})
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if not 0 < length <= 4096:
                return self.respond(413, {"error": "invalid request length"})
            result = predict(self.server.model, json.loads(self.rfile.read(length)))
            return self.respond(200, result)
        except (ValueError, TypeError, KeyError, OverflowError):
            return self.respond(400, {"error": "expected loadPercent in [0,100]"})


if __name__ == "__main__":
    server = ThreadingHTTPServer(("0.0.0.0", 8080), Handler)
    try:
        server.model = load_model(os.environ.get("MODEL_ROOT", "/models"), os.environ["MODEL_SHA256"])
    except (OSError, KeyError, TypeError, ValueError) as error:
        server.model = None
        print(str(error), flush=True)
    server.serve_forever()
