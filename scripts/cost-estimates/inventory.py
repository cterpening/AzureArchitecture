"""Read the audited native roots without deploying or executing Terraform."""

import json
import re
from functools import lru_cache
from pathlib import Path

import hcl2
import yaml
from lark.exceptions import LarkError

ROOT = Path(__file__).resolve().parents[2]
UNKNOWN = object()
MAX_EXPANSION = 1024


def cases():
    catalog = yaml.safe_load(
        (ROOT / "catalog/azure-architecture-catalog.yaml").read_text(encoding="utf-8")
    )
    starters = {x["path"].rstrip("/") for x in catalog["entries"]}
    audit = json.loads((ROOT / "catalog/terraform-audit.json").read_text(encoding="utf-8"))
    roots = {}
    for item in audit["roots"]:
        folder = item["root"]
        if folder.startswith("_"):
            continue
        case = folder.removesuffix("/terraform")
        if case in roots or not (ROOT / folder).is_dir():
            raise ValueError(folder)
        roots[case] = folder
    if not starters <= roots.keys():
        raise ValueError(f"Missing Terraform roots for {sorted(starters - roots.keys())}")
    return roots, starters


def parse(folder):
    return {
        p.name: hcl2.loads(p.read_text(encoding="utf-8-sig"))
        for p in sorted((ROOT / folder).glob("*.tf"))
    }


def lookup(expr, env):
    """Deliberately small allowlist. Unrecognized expressions stay unknown."""
    expr = expr.strip()
    if expr.startswith("(") and expr.endswith(")") and expr[1:-1].count("(") == 0:
        return lookup(expr[1:-1], env)
    if re.fullmatch(r'\d+|true|false|null|"[^"$]*"', expr):
        return json.loads(expr)
    # python-hcl2 also renders a nested null operand as None in a boolean chain.
    if expr == "None":
        return None
    one = re.fullmatch(r"\[([\w.]+)\]", expr)
    if one:
        return [lookup(one[1], env)]
    if expr == "[]":
        return []
    if expr == "{}":
        return {}
    # python-hcl2 serializes literal strings inside toset without their quotes.
    literals = re.fullmatch(r"toset\(\[([A-Za-z][\w-]*(?:, [A-Za-z][\w-]*)*)\]\)", expr)
    if literals:
        names = literals[1].split(", ")
        if not {"true", "false", "null"}.intersection(names):
            return {name: name for name in names}
    indices = re.fullmatch(r"toset\(\[for (\w+) in range\(([\w.]+)\) : tostring\(\1\)\]\)", expr)
    if indices:
        count = lookup(indices[2], env)
        if type(count) is int and 0 <= count <= 1024:
            return {str(i): str(i) for i in range(count)}
        return UNKNOWN
    if expr.count("?") == 1 and ":" in expr:
        cond, branches = expr.split("?", 1)
        if branches.strip().startswith("{for ") and branches.strip().endswith(" : {}"):
            yes, no = branches.rsplit(":", 1)
        else:
            yes, no = branches.split(":", 1)
        flag = lookup(cond, env)
        return lookup(yes if flag else no, env) if isinstance(flag, bool) else UNKNOWN
    # Reading a field from a known null object fails. An unresolved object may
    # still have a value, so it must not silently activate the try() fallback.
    optional = re.fullmatch(
        r'try\(((?:local|var)\.\w+)\.(\w+)( (?:==|!=) "[^"$]*")?, (false|true|null)\)', expr
    )
    if optional:
        source, field, comparison, fallback = optional.groups()
        obj = lookup(source, env)
        if obj is None:
            return json.loads(fallback)
        if isinstance(obj, dict) and field in obj:
            return lookup(source + "." + field + (comparison or ""), env)
        return UNKNOWN
    for op in (" || ", " && ", " == ", " != "):
        if op in expr:
            left, right = (lookup(v, env) for v in expr.split(op, 1))
            if op == " && " and (left is False or right is False):
                return False
            if op == " || " and (left is True or right is True):
                return True
            if left is UNKNOWN or right is UNKNOWN:
                return UNKNOWN
            if op == " == ":
                return left == right
            if op == " != ":
                return left != right
            if not isinstance(left, bool) or not isinstance(right, bool):
                return UNKNOWN
            return left and right if op == " && " else left or right
    if expr.startswith("!"):
        val = lookup(expr[1:], env)
        return not val if isinstance(val, bool) else UNKNOWN
    # Integer index math used in replicas, zone pairs and numbered spoke names.
    arithmetic = re.fullmatch(r"(\w+) ([+-]) (\w+)", expr)
    if arithmetic:
        a, b = lookup(arithmetic[1], env), lookup(arithmetic[3], env)
        if type(a) is int and type(b) is int:
            return a + b if arithmetic[2] == "+" else a - b
        return UNKNOWN
    half = re.fullmatch(r"floor\((\w+) / 2\)", expr)
    if half:
        index = lookup(half[1], env)
        return index // 2 if type(index) is int else UNKNOWN
    formatted = re.fullmatch(r'format\("%0([23])d", (\w+ \+ 1)\)', expr)
    if formatted:
        number = lookup(formatted[2], env)
        return str(number).zfill(int(formatted[1])) if type(number) is int else UNKNOWN
    string = re.fullmatch(r"tostring\((\w+ \+ 1)\)", expr)
    if string:
        number = lookup(string[1], env)
        return str(number) if type(number) is int else UNKNOWN
    func = re.fullmatch(r"(length|toset|lower|upper)\((.+)\)", expr)
    if func:
        op, arg = func.groups()
        val = lookup(arg, env)
        if op == "length" and isinstance(val, (list, dict, str)):
            return len(val)
        if op == "toset" and isinstance(val, list) and all(isinstance(v, str) for v in val):
            return {v: v for v in val}
        if op in ("upper", "lower") and isinstance(val, str):
            return val.upper() if op == "upper" else val.lower()
        return UNKNOWN
    loop = re.fullmatch(r"\{for (\w+) in ([\w.]+) : \1\.(\w+) => \1\}", expr)
    if loop:
        _, source, field = loop.groups()
        vals = lookup(source, env)
        if isinstance(vals, list) and all(
            isinstance(v, dict) and isinstance(v.get(field), str) for v in vals
        ):
            return {v[field]: v for v in vals}
    indexed = re.fullmatch(r"([\w.]+)\[([^\]]+)\](?:\.(.+))?", expr)
    if indexed:
        src, key, tail = indexed.groups()
        seq, i = lookup(src, env), lookup(key, env)
        if (isinstance(seq, dict) and isinstance(i, str) and i in seq) or (
            isinstance(seq, list) and type(i) is int and 0 <= i < len(seq)
        ):
            item = seq[i]
        else:
            return UNKNOWN
        return lookup("item." + tail, {"item": item}) if tail else item
    val = env
    for part in expr.split("."):
        if not isinstance(val, dict) or part not in val:
            return UNKNOWN
        val = val[part]
    return val


@lru_cache(maxsize=32)
def _loop_body(text):
    """Parse only a literal object. HCL parsing does not evaluate its expressions."""
    try:
        parsed = hcl2.loads("item = " + text)
    except (LarkError, ValueError):
        return UNKNOWN
    item = parsed.get("item")
    return item if list(parsed) == ["item"] and isinstance(item, dict) else UNKNOWN


def _collection(expr, env):
    """Expand bounded keyed ranges or a pair of loops with an explicit inner key."""
    outer = re.fullmatch(
        r"merge\(\[for (\w+) , (\w+) in ([\w.]+) : (\{for .+\})"
        r'(?: if (\w+\.\w+ == "\w+"))?\]\)',
        expr,
    )
    contexts = [env]
    if outer:
        key, value, source, expr, condition = outer.groups()
        entries = lookup(source, env)
        if not isinstance(entries, (list, dict)) or len(entries) > MAX_EXPANSION:
            return UNKNOWN
        contexts = []
        for k, v in entries.items() if isinstance(entries, dict) else enumerate(entries):
            scope = {**env, key: k, value: v}
            include = lookup(condition, scope) if condition else True
            if not isinstance(include, bool):
                return UNKNOWN
            if include:
                contexts.append(scope)
    inner = re.fullmatch(
        r"\{for (\w+)(?: , (\w+))? in (range\([\w.]+\)|[\w.]+|\[data, log\])"
        r' : "(.+?)" => (\{.+\})\}',
        expr,
    )
    if not inner:
        return UNKNOWN
    index, name, source, key_expr, body = inner.groups()
    template = _loop_body(body)
    if template is UNKNOWN:
        return UNKNOWN
    result = {}
    for scope in contexts:
        if source.startswith("range("):
            size = lookup(source[6:-1], scope)
            if type(size) is not int or not 0 <= size <= MAX_EXPANSION:
                return UNKNOWN
            values = range(size)
        elif source == "[data, log]":
            values = ["data", "log"]
        else:
            values = lookup(source, scope)
        if not isinstance(values, (list, range)) or len(values) + len(result) > MAX_EXPANSION:
            return UNKNOWN
        for pos, item in enumerate(values):
            bindings = {index: pos, name: item} if name else {index: item}
            active = {**scope, **bindings}
            key = resolve(key_expr, active)
            if not isinstance(key, str) or not key or "$" in key or key in result:
                return UNKNOWN
            result[key] = resolve(template, active)
    return result


def resolve(value, env):
    if isinstance(value, list):
        return [resolve(item, env) for item in value]
    if isinstance(value, dict):
        return {k: resolve(v, env) for k, v in value.items()}
    if not isinstance(value, str) or "${" not in value:
        return value
    # Nested interpolations in comprehensions must be bound to their loop index.
    if value.startswith(("${merge([for ", "${{for i in range(")) and value.endswith("}"):
        return _collection(value[2:-1], env)
    if value == (
        '${[for i in range(var.stamp_count) : {"index": "${i}", '
        '"name": "${format("%02d", i + 1)}"}]}'
    ):
        count = lookup("var.stamp_count", env)
        if type(count) is int and 0 <= count <= 1024:
            return [{"index": i, "name": f"{i + 1:02d}"} for i in range(count)]
        return UNKNOWN
    if value == (
        "${{for i , name in [primary, secondary] : name => "
        '{"region": "${var.regions[i]}", "priority": "${i + 1}"}}}'
    ):
        regions = lookup("var.regions", env)
        if isinstance(regions, list) and len(regions) == 2:
            return {
                key: {"region": regions[i], "priority": i + 1}
                for i, key in enumerate(("primary", "secondary"))
            }
        return UNKNOWN
    # The disabled branch is known even if the enabled branch contains more expressions.
    disabled = re.fullmatch(r"\$\{(var\.\w+) == null \? \{\} : .+\}", value)
    if disabled and lookup(disabled[1], env) is None:
        return {}
    if value.startswith("${") and value.endswith("}") and value.count("${") == 1:
        return lookup(value[2:-1], env)

    def substitute(m):
        v = lookup(m[1], env)
        return str(v) if isinstance(v, (str, int, float)) else "${?}"

    result = re.sub(r"\$\{([^{}]+)\}", substitute, value)
    return UNKNOWN if "${" in result else result


def region(value):
    if isinstance(value, str):
        key = value.lower().replace(" ", "")
        if re.fullmatch(r"[a-z][a-z0-9]{2,30}", key) and key not in ("global", "unknown", "none"):
            return key
    return None


def _read_profile(folder, key, expr):
    """Read only documented local JSON inputs. Never evaluate file or merge calls."""
    direct = re.fullmatch(
        r'\$\{jsondecode\(file\("(tests/(?:audit\.tfvars|site)\.json)"\)\)\.(\w+)\}',
        expr,
    )
    if direct and direct[2] == key:
        base, ref = folder, direct[1]
    elif key == "profile" and expr == '${jsondecode(file("../profile.example.json"))}':
        base, ref = folder.parent, "profile.example.json"
    elif key == "region" and re.fullmatch(
        r'\$\{merge\(jsondecode\(file\("\.\./region\.example\.json"\)\), '
        r'\{"sshPublicKey": "\$\{trimspace\(file\("[^"]+"\)\)\}"\}\)\}',
        expr,
    ):
        # The SSH key override has no effect on sizing. Do not read it.
        base, ref = folder.parent, "region.example.json"
    else:
        return UNKNOWN, None
    path = base / ref
    try:
        if (
            path.resolve() != base.resolve() / ref
            or not path.resolve().is_relative_to(ROOT.resolve())
            or path.stat().st_size > 1_000_000
        ):
            return UNKNOWN, None
        data = json.loads(path.read_text(encoding="utf-8-sig"))
    except (OSError, ValueError):
        return UNKNOWN, None
    if direct:
        return (data.get(key, UNKNOWN) if isinstance(data, dict) else UNKNOWN), ref
    return data, "../" + ref


def _sizes_by_role(value):
    if isinstance(value, str):
        # A literal role list with one explicit database size and one other size.
        model = re.fullmatch(
            r'\$\{\{for role in \[([\w, ]+)\] : role => \{"image_id": "[^"]+", '
            r'"size": "\$\{role == "(\w+)" \? "(Standard_\w+)" : "(Standard_\w+)"\}"\}\}\}',
            value,
        )
        if not model:
            return UNKNOWN
        roles, selected, yes, no = model.groups()
        value = {k: {"size": yes if k == selected else no} for k in roles.split(", ")}
    if not isinstance(value, dict) or not value:
        return UNKNOWN
    if not all(
        isinstance(v, dict) and re.fullmatch(r"Standard_\w+", str(v.get("size")))
        for v in value.values()
    ):
        return UNKNOWN
    return {k: {"size": v["size"]} for k, v in value.items()}


def _example_input(key, value):
    """Project only the topology and sizing attributes used by the estimator."""
    if key == "profiles":
        return _sizes_by_role(value)
    if key == "regions" and isinstance(value, list):
        if (
            len(value) == 2
            and all(region(v) for v in value)
            and region(value[0]) != region(value[1])
        ):
            return value
        return UNKNOWN
    if isinstance(value, dict):
        if key in ("regions", "settings"):
            sites = {k: value.get(k) for k in ("primary", "secondary")}
            if key == "regions" and set(value) != set(sites):
                return UNKNOWN
            if all(isinstance(s, dict) and region(s.get("location")) for s in sites.values()):
                locations = {k: {"location": s["location"]} for k, s in sites.items()}
                if len({region(s["location"]) for s in locations.values()}) == 2:
                    return locations
        if key in ("site", "edge", "profile", "region"):
            projected = {k: value[k] for k in ("region", "location") if region(value.get(k))}
            for field in ("size", "vmSize"):
                if re.fullmatch(r"Standard_\w+", str(value.get(field))):
                    projected[field] = value[field]
            nodes = value.get("nodes")
            if (
                key == "region"
                and isinstance(nodes, dict)
                and len(nodes) == 2
                and all(
                    re.fullmatch(r"[a-zA-Z][\w-]*", k) and isinstance(node, dict)
                    for k, node in nodes.items()
                )
            ):
                projected["nodes"] = {k: {} for k in nodes}
            return projected or UNKNOWN
        if key == "layout":
            zones = value.get("zones")
            if (
                isinstance(zones, list)
                and len(zones) == 2
                and all(v in ("1", "2", "3") for v in zones)
                and zones[0] != zones[1]
            ):
                return {"zones": zones}
        if (
            key in ("disk_gib", "sql_disk_gib")
            and value
            and all(
                k in ("data", "log", "redo_a", "redo_b", "recovery") and type(v) is int and v > 0
                for k, v in value.items()
            )
        ):
            return value
        return UNKNOWN
    if key in ("location", "primary_location", "secondary_location", "region") and region(value):
        return value
    if (
        key in ("vm_size", "node_count", "instance_count", "vm_count", "sku_name")
        and type(value) in (int, str)
        and "$" not in str(value)
        and value != "unknown"
    ):
        return value
    return UNKNOWN


def extract(case, folder, files):
    variables, local, blocks = {}, {}, []
    for name, data in files.items():
        for b in data.get("variable", []):
            for k, spec in b.items():
                variables[k] = spec.get("default", UNKNOWN)
                # Terraform populates omitted optional fields in object defaults.
                shape = str(spec.get("type", ""))
                if (
                    isinstance(variables[k], dict)
                    and shape.startswith("${object({")
                    and shape.count("object(") == 1
                ):
                    fields = re.findall(r'"(\w+)": "\$\{optional\(bool, (true|false)\)\}"', shape)
                    variables[k] = {
                        **{field: flag == "true" for field, flag in fields},
                        **variables[k],
                    }
        for b in data.get("locals", []):
            local.update(b)
        for b in data.get("resource", []):
            for kind, definitions in b.items():
                blocks.extend((name, kind, n, a) for n, a in definitions.items())
    used = []
    example = ROOT / folder / "terraform.tfvars.example"
    if example.exists():
        for k, v in hcl2.loads(example.read_text(encoding="utf-8-sig")).items():
            if k in variables and variables[k] is UNKNOWN:
                variables[k] = v
                used.append(k)
    env = {"var": variables}
    # An explicit test fixture is a labeled planning example for otherwise missing
    # input only. Never use test-run overrides, credentials or arbitrary expressions.
    tests = sorted((ROOT / folder / "tests").glob("*.tftest.hcl"))
    if len(tests) == 1 and region(variables.get("location")) is None:
        fixture = hcl2.loads(tests[0].read_text(encoding="utf-8-sig"))
        for block in fixture.get("variables", []):
            for key, val in block.items():
                if key not in variables or variables[key] is not UNKNOWN:
                    continue
                ref = None
                if isinstance(val, str) and "jsondecode" in val:
                    val, ref = _read_profile(ROOT / folder, key, val)
                projected = _example_input(key, val)
                if projected is not UNKNOWN:
                    variables[key] = projected
                    used.append(f"tests/{tests[0].name}#{key}")
                    if ref:
                        used.append(f"{ref}#{key}")
        for provider in fixture.get("mock_provider", []):
            for mock in provider.get("azurerm", {}).get("mock_data", []):
                rg = mock.get("azurerm_resource_group", {}).get("defaults", {})
                if region(rg.get("location")):
                    labels = [
                        label
                        for doc in files.values()
                        for block in doc.get("data", [])
                        for label in block.get("azurerm_resource_group", {})
                    ]
                    if labels:
                        env["data"] = {
                            "azurerm_resource_group": {
                                label: {"location": rg["location"]} for label in labels
                            }
                        }
                        used.append(f"tests/{tests[0].name}#mock resource group location")
    for _ in range(5):
        env["local"] = resolve(local, env)
    resources, gaps = [], []
    # Preserve empty collections for dependent length() expressions regardless
    # of source file order. Never treat an unresolved count as disabled.
    for _, kind, label, attrs in blocks:
        if "count" in attrs:
            count = resolve(attrs["count"], env)
            if type(count) is int and count == 0:
                env.setdefault(kind, {})[label] = []
    # Resolve resource groups first, then child locations using explicit references.
    for file, kind, label, attrs in sorted(blocks, key=lambda b: b[1] != "azurerm_resource_group"):
        address = kind + "." + label
        count = resolve(attrs.get("count", 1), env)
        if type(count) is not int or count < 0:
            gaps.append(
                (
                    address,
                    file,
                    "Check the enabled flag and instance count in the release plan. Exclude disabled instances and size each active copy.",
                )
            )
            continue
        if not count:
            env.setdefault(kind, {})[label] = []
            continue
        indexed = "for_each" in attrs
        items = resolve(attrs["for_each"], env) if indexed else {"": None}
        if not isinstance(items, dict) or any("$" in str(k) for k in items):
            gaps.append(
                (
                    address,
                    file,
                    "Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries.",
                )
            )
            continue
        for key, value in items.items():
            scope = {**env, "each": {"key": key, "value": value}}
            detail = resolve(attrs, scope)
            place = region(detail.get("location"))
            keypart = "[" + json.dumps(key) + "]" if indexed else ""
            resources.append(
                dict(
                    case=case,
                    file=file,
                    type=kind,
                    address=address + keypart,
                    count=count,
                    region=place,
                    attrs=detail,
                )
            )
            registry = env.setdefault(kind, {})
            entry = {"location": place}
            if indexed:
                registry.setdefault(label, {})[key] = entry
            elif "count" in attrs:
                registry[label] = [entry] * min(count, 1000)
            else:
                registry[label] = entry
    places = {r["region"] for r in resources if r["region"]}
    if not places and region(variables.get("location")):
        places.add(region(variables["location"]))
    for r in resources:
        if "location" in r["attrs"]:
            continue
        refs = [
            v
            for k, v in next(
                a for _, t, n, a in blocks if t + "." + n == r["address"].split("[")[0]
            ).items()
            if k.endswith("_id") and isinstance(v, str) and v.endswith(".id}")
        ]
        scope = env
        if "[" in r["address"]:
            scope = {**env, "each": {"key": json.loads(r["address"].split("[", 1)[1][:-1])}}
        parents = {region(resolve(ref[:-4] + ".location}", scope)) for ref in refs} - {None}
        if len(parents) == 1:
            r["region"] = next(iter(parents))
        elif len(places) == 1:
            r["region"] = next(iter(places))
    # Keep unresolved properties blank, and never export raw configuration in reports.
    resources = json.loads(json.dumps(resources, default=lambda _: None))
    return resources, gaps, sorted(places), used
