"""Run the packed cloud flow's action graph with local SharePoint semantics and OCR of real PNG pixels."""
import argparse
from io import BytesIO
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from urllib.parse import unquote
from zipfile import ZipFile

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from package import FILE, pack


def image(text):
    picture = Image.new("RGB", (840, 150), "white")
    if text:
        ImageDraw.Draw(picture).text((30, 20), text, font=ImageFont.load_default(size=65), fill="black")
    data = BytesIO()
    picture.save(data, "PNG")
    return data.getvalue()


class Fixture:
    def __init__(self, pages, filename):
        self.pages = pages
        self.file = {"ID": 12, "{Identifier}": "sample", "{FilenameWithExtension}": filename}
        self.fields = {"OCRStatus": "", "OCRText": ""}
        self.version = 1
        self.ocr_calls = 0
        self.race = self.unavailable = False


class Run:
    def __init__(self, flow, fixture, image_name):
        self.flow, self.fixture, self.image_name = flow, fixture, image_name
        self.outputs = {}
        self.variables = {}
        self.items = {}
        self.finished = False

    def expression(self, code):
        pattern = r"\?\[|'(?:[^']|'')*'|[A-Za-z][A-Za-z0-9_]*|[()[\],]"
        tokens = re.findall(pattern, code)
        pos = 0

        def read():
            nonlocal pos
            name = tokens[pos]
            pos += 1
            if name.startswith("'"):
                value = name[1:-1].replace("''", "'")
            else:
                assert tokens[pos] == "("
                pos += 1
                args = []
                while tokens[pos] != ")":
                    args.append(read())
                    if tokens[pos] == ",":
                        pos += 1
                pos += 1
                funcs = {"triggerBody": lambda: self.fixture.file, "items": self.items.get, "variables": self.variables.get,
                    "outputs": self.outputs.get, "body": lambda key: self.outputs[key]["body"],
                    "coalesce": lambda *values: next((x for x in values if x is not None), None), "json": json.loads,
                    "concat": lambda *values: "".join(values), "decodeUriComponent": unquote, "length": len,
                    "trim": str.strip, "toLower": str.lower, "empty": lambda x: not x, "if": lambda q, a, b: a if q else b,
                    "string": lambda x: json.dumps(x) if not isinstance(x, str) else x}
                value = funcs[name](*args)
            while pos < len(tokens) and tokens[pos] == "?[":
                pos += 1
                key = read()
                assert tokens[pos] == "]"
                pos += 1
                value = value.get(key) if isinstance(value, dict) else None
            return value

        result = read()
        assert pos == len(tokens)
        return result

    def value(self, v):
        if isinstance(v, str):
            if v.startswith("@"):
                return self.expression(v[1:])
            return re.sub(r"@\{([^}]+)}", lambda m: str(self.expression(m[1])), v)
        if isinstance(v, dict):
            return {k: self.value(x) for k, x in v.items()}
        if isinstance(v, list):
            return [self.value(x) for x in v]
        return v

    def condition(self, code):
        op, values = next(iter(code.items()))
        if op == "not":
            return not self.condition(values)
        if op in {"or", "and"}:
            return (any if op == "or" else all)(self.condition(x) for x in values)
        left, right = self.value(values)
        return {"endsWith": lambda: left.endswith(right), "equals": lambda: left == right,
                "greater": lambda: left > right, "lessOrEquals": lambda: left <= right}[op]()

    def connector(self, action):
        inputs = action["inputs"]
        op, params = inputs["host"]["operationId"], self.value(inputs["parameters"])
        item = self.fixture
        if op == "GetFileContent":
            assert params["id"] == item.file["{Identifier}"]
            return item.pages
        if op == "aibuilderpredict_textrecognition":
            item.ocr_calls += 1
            if item.unavailable:
                raise ConnectionError("OCR offline")
            actual = subprocess.run(["docker", "run", "--rm", "-i", self.image_name],
                                    input=params["item/requestv2/base64Encoded"], capture_output=True, check=True)
            lines = [dict(text=line) for line in actual.stdout.decode().splitlines() if line.strip()]
            return {"responsev2": {"predictionOutput": {"results": [{"lines": lines}]}}}
        assert op == "HttpRequest" and "/items(12)" in params["parameters/uri"]
        if params["parameters/method"] == "GET":
            return {"d": {**item.fields, "__metadata": {"etag": f'"{item.version}"'}, "File": {"UIVersionLabel": "1.0"}}}
        assert params["parameters/headers"]["X-HTTP-Method"] == "MERGE"
        if item.race:
            item.fields.update({"OCRStatus": "Reviewed", "OCRText": "Manual correction"})
            item.version += 1
            item.race = False
        if params["parameters/headers"]["IF-MATCH"] != f'"{item.version}"':
            raise ConnectionError("412 observable edit")
        item.fields.update(json.loads(params["parameters/body"]))
        item.version += 1
        return {}

    def run(self, actions):
        states = {}
        for name, action in actions.items():
            if self.finished:
                return False
            if not all(states[pred] in valid for pred, valid in action.get("runAfter", {}).items()):
                states[name] = "Skipped"
                continue
            kind = action["type"]
            state = "Succeeded"
            if kind in {"OpenApiConnection", "Http"}:
                try:
                    self.outputs[name] = {"body": self.connector(action)}
                except ConnectionError:
                    state = "Failed"
            elif kind == "Compose":
                self.outputs[name] = self.value(action["inputs"])
            elif kind == "InitializeVariable":
                var, = action["inputs"]["variables"]
                self.variables[var["name"]] = var["value"]
            elif kind == "AppendToStringVariable":
                self.variables[action["inputs"]["name"]] += self.value(action["inputs"]["value"])
            elif kind == "Foreach":
                for item in self.value(action["foreach"]):
                    self.items[name] = item
                    if not self.run(action["actions"]):
                        state = "Failed"
                        break
            elif kind in {"If", "Scope"}:
                branch = action if kind == "Scope" or self.condition(action["expression"]) else action["else"]
                state = "Succeeded" if self.run(branch["actions"]) else "Failed"
            elif kind == "Terminate":
                assert action["inputs"]["runStatus"] == "Failed"
                self.finished = True
                return False
            else:
                raise ValueError("Unhandled action " + kind)
            states[name] = state
        return not any(s == "Failed" for s in states.values())


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--ocr-image", required=True)
    args = cli.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        archive = Path(folder) / "solution.zip"
        pack(archive, "https://example.sharepoint.com/sites/plant", "00000000-0000-0000-0000-000000000017")
        with ZipFile(archive) as z:
            definition = json.loads(z.read(FILE))["properties"]["definition"]
        def run(fixture):
            return Run(definition, fixture, args.ocr_image).run(definition["actions"])
        legible = Fixture(image("TRANSISTOR Q47"), "label.png")
        assert run(legible) and legible.fields["OCRText"] == "TRANSISTOR Q47" and legible.fields["OCRStatus"] == "Indexed"
        assert run(legible) and legible.ocr_calls == 1
        blank = Fixture(image(""), "blank.png")
        assert run(blank) and blank.fields["OCRStatus"] == "NeedsReview" and blank.fields["OCRText"] == ""
        blank.fields.update({"OCRStatus": "Reviewed", "OCRText": "Reviewed manually"})
        assert run(blank) and blank.fields["OCRText"] == "Reviewed manually" and blank.ocr_calls == 1
        unsupported = Fixture(b"text", "note.txt")
        assert run(unsupported) and unsupported.fields["OCRStatus"] == "NeedsReview" and unsupported.ocr_calls == 0
        race = Fixture(legible.pages, "racing.png")
        race.race = True
        assert not run(race) and race.fields["OCRText"] == "Manual correction"
        retry = Fixture(legible.pages, "retry.png")
        retry.unavailable = True
        assert not run(retry) and retry.fields["OCRStatus"] == "Retry"
        retry.unavailable = False
        assert run(retry) and retry.fields["OCRStatus"] == "Indexed"
    print("Recognized TRANSISTOR Q47, routed blank and unsupported inputs to review, preserved concurrent edits and replayed a failed OCR call.")


if __name__ == "__main__":
    main()
