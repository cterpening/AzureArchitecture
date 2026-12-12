"""Execute the repository's APIM XML subset and compile each C# policy expression on PowerShell 7/.NET."""
import json
from pathlib import Path
import re
import subprocess
import threading
import time
from xml.etree import ElementTree


HERE = Path(__file__).resolve().parent


class Gateway:
    def __init__(self, directory, values, send):
        self.values, self.send, self.cache = values, send, {}
        self.lock = threading.Lock()
        self.policies = {p.stem: ElementTree.parse(p).getroot() for p in (HERE.parent / "policies").glob("*.xml")}
        self.expressions = {}
        for xml in self.policies.values():
            for node in xml.iter():
                for val in [*node.attrib.values(), node.text or ""]:
                    if val.startswith("@") and val not in self.expressions:
                        self.expressions[val] = len(self.expressions)
        methods = []
        for expr, idx in self.expressions.items():
            csharp = self.named(expr)
            if csharp.startswith("@("):
                body = "{ return " + csharp[1:] + "; }"
            else:
                assert csharp.startswith("@{")
                body = csharp[1:]
            methods.append(f"static object E{idx}(GatewayContext context) " + body)
        cases = "\n".join(f"case {idx}: output=E{idx}(context); break;" for idx in self.expressions.values())
        dispatcher = """
            public static string Run(string json) {
                var message=JObject.Parse(json); var context=new GatewayContext(message); object output;
                switch((int)message["id"]) { """ + cases + """ default: throw new Exception(); }
                return Newtonsoft.Json.JsonConvert.SerializeObject(new { value = output });
            }
        """
        source = Path(directory) / "Expressions.cs"
        source.write_text("#pragma warning disable SYSLIB0023\n" + (HERE / "Context.cs").read_text() +
                          "\npublic static class PolicyExpressions {\n" + "\n".join(methods) + dispatcher + "\n}")
        self.process = subprocess.Popen(["pwsh", "-NoProfile", "-NonInteractive", "-File", str(HERE / "expressions.ps1"), str(source)],
                                       text=True, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        if self.process.stdout.readline().strip() != "ready":
            raise RuntimeError("APIM policy C# compilation failed")

    def close(self):
        self.process.stdin.close()
        self.process.wait(timeout=15)

    def named(self, text):
        return re.sub(r"\{\{([a-z-]+)}}", lambda m: self.values[m[1]], text)

    def evaluate(self, expression, ctx):
        if not expression.startswith("@"):
            return self.named(expression)
        with self.lock:
            self.process.stdin.write(json.dumps({**ctx, "id": self.expressions[expression]}) + "\n")
            self.process.stdin.flush()
            result = json.loads(self.process.stdout.readline())
        if "failure" in result:
            raise RuntimeError(result["failure"])
        return result["value"]

    def invoke(self, operation, headers, query):
        ctx = {"headers": headers, "query": query, "variables": {}}
        def val(expression):
            return self.evaluate(expression, ctx)

        def message(node):
            result = {"headers": []}
            for step in node:
                if step.tag == "set-header":
                    result["headers"].extend([(step.get("name"), val(v.text)) for v in step.findall("value")])
                elif step.tag == "set-status":
                    result["status"] = int(step.get("code"))
                elif step.tag in {"set-body", "set-url", "set-method"}:
                    result[step.tag[4:]] = val(step.text)
                else:
                    raise ValueError("Unknown message instruction " + step.tag)
            return result

        def run(node):
            for step in node:
                kind = step.tag
                if kind == "base":
                    continue
                if kind == "set-variable":
                    ctx["variables"][step.get("name")] = val(step.get("value"))
                elif kind == "choose":
                    for branch in step:
                        if val(branch.get("condition")):
                            answer = run(branch)
                            if answer is not None:
                                return answer
                            break
                elif kind == "cache-store-value":
                    self.cache[val(step.get("key"))] = (val(step.get("value")), time.time() + int(step.get("duration")))
                elif kind == "cache-lookup-value":
                    entry, expiry = self.cache.get(val(step.get("key")), ("", 0))
                    ctx["variables"][step.get("variable-name")] = entry if expiry > time.time() else step.get("default-value")
                elif kind == "cache-remove-value":
                    self.cache.pop(val(step.get("key")), None)
                elif kind == "send-request":
                    request = message(step)
                    ctx["variables"][step.get("response-variable-name")] = self.send(request)
                elif kind == "return-response":
                    return message(step)
                else:
                    raise ValueError("Unknown APIM instruction " + kind)
            return None

        response = run(self.policies[operation].find("inbound"))
        assert response is not None
        return response
