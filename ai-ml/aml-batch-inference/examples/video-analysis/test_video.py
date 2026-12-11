import json
from pathlib import Path
import tempfile
import unittest

import av

from make_fixture import create
from video_analysis import read_segments, score, train

HERE = Path(__file__).resolve().parent


class VideoTest(unittest.TestCase):
    def test_real_frame_times_versioned_model_and_retry(self):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            video = work / "clip.mkv"
            create(video)
            model, out = work / "model", work / "scores"
            train(HERE / "calibration.csv", "1", model)
            path = score(video, HERE / "segments.json", model, out)
            content = path.read_bytes()
            rows = [json.loads(line) for line in content.splitlines()]
            self.assertEqual(rows[0]["model_version"], "1")
            self.assertEqual([(r["timestamp_ms"], r["segment"], r["label"]) for r in rows if r["type"] == "prediction"],
                             [(0, "start", "stop"), (100, "start", "stop"), (300, "restart", "run"), (400, "steady", "run")])
            self.assertEqual([(r["id"], r["frame_count"], r["status"]) for r in rows if r["type"] == "segment"],
                             [("start", 2, "scored"), ("gap", 0, "no_frames"), ("restart", 1, "scored"), ("steady", 1, "scored")])
            self.assertEqual(score(video, HERE / "segments.json", model, out), path)
            self.assertEqual(path.read_bytes(), content)
            train(HERE / "calibration.csv", "2", model)
            self.assertNotEqual(score(video, HERE / "segments.json", model, out), path)
            video.write_bytes(b"not a video")
            with self.assertRaises(av.error.InvalidDataError):
                score(video, HERE / "segments.json", model, out)
            self.assertEqual(len(list(out.iterdir())), 2)
            self.assertEqual(path.read_bytes(), content)

    def test_ambiguous_intervals(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "overlap.json"
            path.write_text('[{"id":"first","start_ms":0,"end_ms":10},{"id":"second","start_ms":9,"end_ms":15}]')
            with self.assertRaisesRegex(ValueError, "non-overlapping"):
                read_segments(path)


if __name__ == "__main__":
    unittest.main()
