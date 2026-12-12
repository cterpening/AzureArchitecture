"""Execute the fixture's Logic Apps expressions and control flow against actual HTTP services."""
import re
from urllib.parse import quote


class WorkflowError(Exception):
    pass


class Expressions:
    token = re.compile(r"\s*('[^']*'|\?\[|[\w]+|[(),\]])")

    def __init__(self, params, results):
        self.params, self.results = params, results

    def eval(self, obj):
        if isinstance(obj, list):
            return [self.eval(k) for k in obj]
        if isinstance(obj, dict):
            return {k: self.eval(v) for k, v in obj.items()}
        if not isinstance(obj, str) or not obj.startswith("@"):
            return obj
        raw = obj[1:]
        tokens = self.token.findall(raw)
        assert not self.token.sub("", raw).strip(), raw
        i = 0
        def pop(expected=None):
            nonlocal i
            t = tokens[i]
            i += 1
            assert expected is None or t == expected, (raw, expected, t)
            return t
        def parse():
            atom = pop()
            if atom.startswith("'"):
                value = atom[1:-1]
            else:
                pop("(")
                args = []
                if tokens[i] != ")":
                    args.append(parse())
                    while tokens[i] == ",":
                        pop(",")
                        args.append(parse())
                pop(")")
                funcs = {"parameters": lambda k: self.params[k], "outputs": lambda k: self.results[k],
                         "body": lambda k: self.results[k]["body"], "uriComponent": lambda x: quote(x, safe=""),
                         "concat": lambda *xs: "".join(xs), "coalesce": lambda *xs: next((x for x in xs if x is not None), None),
                         "length": len}
                value = funcs[atom](*args)
            while i < len(tokens) and tokens[i] == "?[":
                pop("?[")
                key = pop()[1:-1]
                pop("]")
                value = value.get(key) if value is not None else None
            return value
        result = parse()
        assert i == len(tokens), raw
        return result

    def predicate(self, expr):
        key, values = next(iter(expr.items()))
        if key == "or":
            return any(self.predicate(v) for v in values)
        assert key == "equals"
        left, right = self.eval(values)
        return left == right


def execute(definition, params, transport):
    results, statuses = {}, {}
    expr = Expressions(params, results)
    def actions(block):
        pending = dict(block)
        while pending:
            old = len(pending)
            for name, step in list(pending.items()):
                deps = step.get("runAfter", {})
                if not all(d in statuses for d in deps):
                    continue
                del pending[name]
                if any(statuses[n] not in allowed for n, allowed in deps.items()):
                    statuses[name] = "Skipped"
                    continue
                kind = step["type"]
                if kind == "Http":
                    resp = transport(name, expr.eval(step["inputs"]))
                    results[name] = resp
                    statuses[name] = "Succeeded" if 200 <= resp["statusCode"] < 300 else "Failed"
                elif kind == "Compose":
                    results[name] = expr.eval(step["inputs"])
                    statuses[name] = "Succeeded"
                elif kind == "If":
                    branch = step if expr.predicate(step["expression"]) else step.get("else", {})
                    actions(branch.get("actions", {}))
                    statuses[name] = "Succeeded"
                elif kind == "Terminate":
                    raise WorkflowError(step["inputs"]["runError"]["code"])
                else:
                    raise AssertionError(kind)
            assert old > len(pending), "Unsatisfied workflow dependencies"
    actions(definition["actions"])
    return statuses
