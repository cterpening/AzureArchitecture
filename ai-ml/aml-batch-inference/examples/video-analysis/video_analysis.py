"""Train a small RGB classifier and score video frames at their presentation timestamps."""
import argparse
from collections import Counter, defaultdict
import csv
import hashlib
import json
import math
import os
from pathlib import Path
import tempfile

import av
from PIL import ImageStat


def train(calibration, version, output):
    values = defaultdict(list)
    with calibration.open(encoding="utf-8", newline="") as rows:
        for row in csv.DictReader(rows):
            label = row["label"].strip()
            rgb = [float(row[channel]) for channel in ("red", "green", "blue")]
            if not label or not all(0 <= x <= 255 for x in rgb):
                raise ValueError("Calibration needs a label and three RGB values from 0 through 255.")
            values[label].append(rgb)
    if len(values) < 2 or not version.strip():
        raise ValueError("Supply a model version and at least two calibration labels.")
    centers = {k: [sum(channel) / len(samples) for channel in zip(*samples)]
               for k, samples in sorted(values.items())}
    output.mkdir(parents=True, exist_ok=True)
    (output / "model.json").write_text(json.dumps({"version": version, "centers": centers}, indent=2) + "\n",
                                       encoding="utf-8")


def read_segments(file):
    segments = json.loads(file.read_text(encoding="utf-8"))
    if not isinstance(segments, list) or not segments:
        raise ValueError("Supply at least one named time interval.")
    seen = set()
    previous_end = 0
    for segment in segments:
        name, start, end = (segment[k] for k in ("id", "start_ms", "end_ms"))
        if (not isinstance(name, str) or not name.strip() or name in seen or type(start) is not int
                or type(end) is not int or start < previous_end or end <= start):
            raise ValueError("Intervals must be ordered, uniquely named and non-overlapping, with integer millisecond bounds.")
        previous_end = end
        seen.add(name)
    return segments


def score(video, manifest, model_dir, output):
    segments = read_segments(manifest)
    model_file = model_dir / "model.json"
    model = json.loads(model_file.read_text(encoding="utf-8"))
    centers = model["centers"]
    if (not isinstance(model["version"], str) or not model["version"].strip() or len(centers) < 2
            or any(not label or len(rgb) != 3 or not all(isinstance(v, (int, float)) and 0 <= v <= 255 for v in rgb)
                   for label, rgb in centers.items())):
        raise ValueError("Invalid RGB model.")
    hashes = {}
    for name, file in (("video", video), ("segments", manifest), ("model", model_file)):
        with file.open("rb") as stream:
            hashes[name] = hashlib.file_digest(stream, "sha256").hexdigest()
    receipt = {"type": "input", "format": 1, "sha256": hashes, "model_version": model["version"]}
    dest = output / (hashlib.sha256(json.dumps(receipt, sort_keys=True).encode()).hexdigest() + ".jsonl")
    output.mkdir(parents=True, exist_ok=True)
    counts = [Counter() for _ in segments]
    position = 0
    previous_time = None
    with tempfile.NamedTemporaryFile(dir=output, mode="w", suffix=".tmp", delete=False, encoding="utf-8") as out:
        temp = Path(out.name)
    try:
        with temp.open("w", encoding="utf-8") as out, av.open(str(video)) as container:
            def emit(value):
                out.write(json.dumps(value, sort_keys=True) + "\n")
            emit(receipt)
            if not container.streams.video:
                raise ValueError("No video stream in the input.")
            stream = container.streams.video[0]
            origin = None if stream.start_time is None else stream.start_time * stream.time_base
            for frame in container.decode(stream):
                if frame.pts is None:
                    raise ValueError("A frame has no presentation timestamp.")
                pts = frame.pts * frame.time_base
                if origin is None:
                    origin = pts
                if previous_time is not None and pts <= previous_time:
                    raise ValueError("Expected increasing presentation timestamps.")
                previous_time = pts
                ms = math.floor((pts - origin) * 1000)
                while position < len(segments) and ms >= segments[position]["end_ms"]:
                    position += 1
                if position == len(segments):
                    break
                segment = segments[position]
                if ms < segment["start_ms"]:
                    continue
                rgb = ImageStat.Stat(frame.to_image().convert("RGB")).mean
                label = min(centers, key=lambda key: (sum((v - c) ** 2 for v, c in zip(rgb, centers[key])), key))
                counts[position][label] += 1
                emit({"type": "prediction", "segment": segment["id"], "timestamp_ms": ms, "label": label})
            if previous_time is None:
                raise ValueError("No decodable video frames.")
            for segment, labels in zip(segments, counts):
                emit({"type": "segment", **segment, "status": "scored" if labels else "no_frames",
                      "labels": dict(labels), "frame_count": sum(labels.values())})
        os.replace(temp, dest)
    finally:
        temp.unlink(missing_ok=True)
    return dest


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="operation", required=True)
    training = commands.add_parser("train")
    training.add_argument("--calibration", type=Path, required=True)
    training.add_argument("--version", required=True)
    scoring = commands.add_parser("score")
    scoring.add_argument("--video", type=Path, required=True)
    scoring.add_argument("--segments", type=Path, required=True)
    scoring.add_argument("--model", type=Path, required=True)
    for command in (training, scoring):
        command.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.operation == "train":
        train(args.calibration, args.version, args.output)
    else:
        print(score(args.video, args.segments, args.model, args.output))
