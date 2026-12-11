"""Run the HTTP, ParseJson and routing actions in this starter's deployed workflow against loopback endpoints."""
import json
import re
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from jsonschema import FormatChecker, validate


def request(method, uri, body=None, headers=None):
    data = json.dumps(body).encode() if body is not None else None
    req = Request(uri, data=data, method=method, headers={"Content-Type": "application/json", **(headers or {})})
    try:
        response = urlopen(req, timeout=10)
    except HTTPError as exc:
        response = exc
    with response:
        content = response.read()
        return {"statusCode": response.status, "headers": dict(response.headers),
                "body": json.loads(content) if content else None}


class Workflow:
    def __init__(self, definition, parameters):
        self.definition = definition
        self.parameters = parameters
        self.results = {}
        self.states = {}

    def value(self, item):
        if isinstance(item, list):
            return [self.value(v) for v in item]
        if isinstance(item, dict):
            return {k: self.value(v) for k, v in item.items()}
        if not isinstance(item, str) or not item.startswith("@"):
            return item
        if item.startswith("@concat('orders/', "):
            return "orders/" + self.value("@" + item[len("@concat('orders/', "):-1])
        match = re.fullmatch(r"@(parameters|body|outputs)\('([^']+)'\)((?:\['[^']+'\])*)", item)
        if not match:
            raise ValueError(f"Unsupported expression in local workflow fixture: {item}")
        kind, name, path = match.groups()
        data = self.parameters[name] if kind == "parameters" else self.results[name]
        if kind == "body":
            data = data["body"]
        for key in re.findall(r"\['([^']+)'\]", path):
            data = data[key]
        return data

    def run(self, actions):
        pending = dict(actions)
        while pending:
            ready = [name for name, action in pending.items() if action.get("runAfter", {}).keys() <= self.states.keys()]
            if not ready:
                raise ValueError("Invalid action dependencies")
            for name in ready:
                action = pending.pop(name)
                if any(self.states[key] not in allowed for key, allowed in action.get("runAfter", {}).items()):
                    self.states[name] = "Skipped"
                    continue
                kind = action["type"]
                state = "Succeeded"
                if kind == "Http":
                    inputs = self.value(action["inputs"])
                    result = request(inputs["method"], inputs["uri"], inputs.get("body"), inputs.get("headers"))
                    self.results[name] = result
                    state = "Succeeded" if 200 <= result["statusCode"] < 300 else "Failed"
                elif kind == "ParseJson":
                    inputs = self.value(action["inputs"])
                    from jsonschema import ValidationError
                    try:
                        validate(inputs["content"], inputs["schema"], format_checker=FormatChecker())
                        self.results[name] = {"body": inputs["content"]}
                    except ValidationError:
                        state = "Failed"
                elif kind == "If":
                    left, right = self.value(action["expression"]["equals"])
                    state = self.run((action if left == right else action["else"])["actions"])
                elif kind == "Scope":
                    state = self.run(action["actions"])
                elif kind == "Terminate":
                    state = action["inputs"]["runStatus"]
                else:
                    raise ValueError(f"Unsupported action {kind}")
                self.states[name] = state
        return "Failed" if any(self.states[name] == "Failed" for name in actions) else "Succeeded"
