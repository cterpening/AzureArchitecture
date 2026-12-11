"""Persist camera inputs, verified ONNX artifacts and versioned predictions on the edge host."""
import base64
import hashlib
import io
import json
from pathlib import Path
import re
import sqlite3
from uuid import NAMESPACE_URL, uuid5

import numpy as np
import onnxruntime as ort
from PIL import Image


MAX_MODEL = 32 * 1024 * 1024
MAX_FRAME = 1024 * 1024


def session(data):
    options = ort.SessionOptions()
    options.intra_op_num_threads = 1
    options.inter_op_num_threads = 1
    runner = ort.InferenceSession(data, options, providers=["CPUExecutionProvider"])
    # Check both the named I/O contract and a representative inference before activating a model.
    score(runner, np.zeros([1, 64], dtype=np.float32))
    return runner


def score(runner, pixels):
    prediction = runner.run(["defect_probability"], {"pixels": pixels})[0]
    if prediction.shape != (1, 1) or not np.isfinite(prediction).all() or not 0 <= prediction.item() <= 1:
        raise ValueError("Model must return one finite defect probability")
    return float(prediction.item())


def validated_picture(encoded):
    if len(encoded) > 4 * (MAX_FRAME // 3 + 1):
        raise ValueError("Frame exceeds the size limit")
    data = base64.b64decode(encoded, validate=True)
    with Image.open(io.BytesIO(data)) as picture:
        if picture.format not in {"PNG", "JPEG"} or picture.width * picture.height > 4_000_000:
            raise ValueError("Expected a PNG or JPEG up to four megapixels")
        pixels = np.asarray(picture.convert("L").resize((8, 8), Image.Resampling.BILINEAR), dtype=np.float32)
    return data, pixels.reshape(1, 64) / 255


class EdgeState:
    def __init__(self, path, device):
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        self.device = device
        self.db = sqlite3.connect(path)
        self.db.execute("pragma journal_mode=WAL")
        self.db.executescript("""
            create table if not exists model(slot integer primary key check(slot=1), revision integer, version text,
                                             digest text, artifact blob);
            create table if not exists frames(id text primary key, fingerprint text, captured text, pixels blob,
                                             prediction text, acknowledged integer default 0);
        """)
        self.runner = None
        row = self.db.execute("select artifact from model where slot=1").fetchone()
        if row:
            self.runner = session(row[0])

    def current(self):
        row = self.db.execute("select revision,version,digest from model where slot=1").fetchone()
        return row or (0, None, None)

    def activate(self, revision, model, artifact):
        current_revision, current_version, current_digest = self.current()
        if revision <= current_revision:
            return False
        digest = hashlib.sha256(artifact).hexdigest()
        if not 0 < len(artifact) <= MAX_MODEL or digest != model["sha256"]:
            raise ValueError("Model checksum or size is invalid")
        version = model["version"]
        if not re.fullmatch(r"[A-Za-z0-9_.-]{1,64}", version):
            raise ValueError("Invalid model version")
        if version == current_version and digest != current_digest:
            raise ValueError("An active version cannot be overwritten")
        candidate = session(artifact)
        with self.db:
            self.db.execute("insert or replace into model values(1,?,?,?,?)", (revision, version, digest, artifact))
        self.runner = candidate
        return True

    def enqueue(self, frame):
        frame_id, captured = frame["frameId"], frame["capturedAt"]
        if not isinstance(frame_id, str) or not 1 <= len(frame_id) <= 128 or not isinstance(captured, str):
            raise ValueError("The camera must supply a stable frame ID and capture timestamp")
        data, pixels = validated_picture(frame["imageBase64"])
        digest = hashlib.sha256(data).hexdigest()
        with self.db:
            self.db.execute("insert or ignore into frames(id, fingerprint, captured, pixels) values(?,?,?,?)",
                            (frame_id, digest, captured, pixels.tobytes()))
            existing = self.db.execute("select fingerprint,captured from frames where id=?", (frame_id,)).fetchone()
            if existing != (digest, captured):
                raise ValueError("Conflicting payload for the same camera frame ID")

    def classify_one(self):
        if not self.runner:
            return False
        row = self.db.execute("select id,captured,pixels from frames where prediction is null order by rowid limit 1").fetchone()
        if not row:
            return False
        frame_id, captured, pixels = row
        confidence = score(self.runner, np.frombuffer(pixels, dtype=np.float32).reshape(1, 64))
        _, version, digest = self.current()
        result = {"eventId": str(uuid5(NAMESPACE_URL, json.dumps([self.device, frame_id]))),
                  "deviceId": self.device, "frameId": frame_id, "capturedAt": captured,
                  "modelVersion": version, "modelSha256": digest, "defectProbability": confidence,
                  "classification": "defect" if confidence >= .5 else "normal"}
        with self.db:
            self.db.execute("update frames set pixels=null, prediction=? where id=?", (json.dumps(result), frame_id))
        return True

    def pending(self):
        row = self.db.execute("""select id,prediction from frames where acknowledged=0 and prediction is not null
                                 order by rowid limit 1""").fetchone()
        return row

    def acknowledge(self, frame_id):
        with self.db:
            self.db.execute("update frames set acknowledged=1 where id=?", (frame_id,))

    def close(self):
        self.db.close()
