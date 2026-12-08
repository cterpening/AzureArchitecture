import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

PROCESSOR = Path(__file__).resolve().parents[1] / "task-processor.py"


class BatchProcessing(unittest.TestCase):
    def test_empty_and_populated_directories(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / "input"
            source.mkdir()
            results = root / "report.json"
            output = root / "output"
            command = [sys.executable, str(PROCESSOR), "--input", str(source), "--output",
                       str(output), "--operation", "wordcount", "--results-file", str(results)]
            subprocess.run(command, check=True, capture_output=True)
            self.assertEqual(json.loads(results.read_text()), [])
            (source / "example.txt").write_text("one two\nthree")
            subprocess.run(command, check=True, capture_output=True)
            self.assertEqual((output / "processed_example.txt").read_text(), "Word count: 3\n")
            self.assertEqual(json.loads(results.read_text())[0]["status"], "success")
