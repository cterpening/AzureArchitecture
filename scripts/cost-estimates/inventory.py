"""Read the audited native roots without deploying or executing Terraform."""

import json
import re
from pathlib import Path

import hcl2
import yaml

ROOT = Path(__file__).resolve().parents[2]
UNKNOWN = object()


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
        if isinstance(seq, dict) and i in seq:
            item = seq[i]
        elif isinstance(seq, list) and isinstance(i, int) and 0 <= i < len(seq):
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


def resolve(value, env):
    if isinstance(value, list):
        return [resolve(item, env) for item in value]
    if isinstance(value, dict):
        return {k: resolve(v, env) for k, v in value.items()}
    if not isinstance(value, str) or "${" not in value:
        return value
    # Nested interpolations in comprehensions must be bound to their loop index.
    # Only recognize the two complete stamp shapes used by the native starters.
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
                if (
                    key in variables
                    and variables[key] is UNKNOWN
                    and key
                    in (
                        "location",
                        "primary_location",
                        "secondary_location",
                        "region",
                        "vm_size",
                        "node_count",
                        "instance_count",
                        "vm_count",
                        "sku_name",
                    )
                ):
                    if isinstance(val, (int, str)) and "$" not in str(val) and val != "unknown":
                        variables[key] = val
                        used.append(f"tests/{tests[0].name}#{key}")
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
                (address, file, "Resolve the conditional count before including this resource.")
            )
            continue
        if not count:
            env.setdefault(kind, {})[label] = []
            continue
        indexed = "for_each" in attrs
        items = resolve(attrs["for_each"], env) if indexed else {"": None}
        if not isinstance(items, dict) or any("$" in str(k) for k in items):
            gaps.append((address, file, "Provide the instance map and locations for for_each."))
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
