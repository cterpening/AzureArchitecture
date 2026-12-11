"""Serve a fixed two-layer XOR model using CUDA for every prediction."""
import argparse
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
from urllib.parse import parse_qs, urlsplit

import torch


class Model:
    def __init__(self):
        if not torch.cuda.is_available():
            raise RuntimeError("A CUDA device is required.")
        self.device_name = torch.cuda.get_device_name(0)
        self.hidden_weights = torch.tensor([[1, 1], [1, 1]], dtype=torch.float32, device="cuda")
        self.hidden_bias = torch.tensor([0, -1], dtype=torch.float32, device="cuda")
        self.output_weights = torch.tensor([1, -2], dtype=torch.float32, device="cuda")

    @torch.inference_mode()
    def predict(self, left, right):
        inputs = torch.tensor([left, right], dtype=torch.float32, device="cuda")
        hidden = torch.relu(self.hidden_weights @ inputs + self.hidden_bias)
        return int((self.output_weights @ hidden).item())


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        url = urlsplit(self.path)
        if url.path == "/ready":
            return self.reply(200, {"ready": True, "device": self.server.model.device_name})
        if url.path != "/predict":
            return self.reply(404, {"error": "Unknown path"})
        values = parse_qs(url.query, keep_blank_values=True)
        if set(values) != {"left", "right"} or any(v not in (["0"], ["1"]) for v in values.values()):
            return self.reply(400, {"error": "Supply one binary left and right input."})
        prediction = self.server.model.predict(int(values["left"][0]), int(values["right"][0]))
        self.reply(200, {"model": "xor-v1", "device": self.server.model.device_name, "prediction": prediction})

    def reply(self, status, value):
        body = json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--self-test", action="store_true")
    model = Model()
    outputs = [model.predict(left, right) for left, right in [(0, 0), (0, 1), (1, 0), (1, 1)]]
    if outputs != [0, 1, 1, 0]:
        raise RuntimeError(f"GPU model failed startup test with {outputs}")
    if args.parse_args().self_test:
        print(json.dumps({"device": model.device_name, "predictions": outputs}))
        return
    with HTTPServer(("0.0.0.0", 8080), Handler) as server:
        server.model = model
        server.serve_forever()


if __name__ == "__main__":
    main()
