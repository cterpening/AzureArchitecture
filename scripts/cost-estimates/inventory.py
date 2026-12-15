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


def _literal_dns_zones(source):
    """Recover quoted zone names before toset loses the distinction from var.name."""
    attrs = [
        node
        for node in hcl2.parses(source).find_data("attribute")
        if node.children[0].children[0] == "private_dns_zones"
    ]
    if len(attrs) != 1:
        return UNKNOWN
    meta = attrs[0].children[-1].meta
    raw = source[meta.start_pos : meta.end_pos]
    match = re.fullmatch(r"toset\(\s*\[(.*)\]\s*\)", raw, re.DOTALL)
    if not match:
        return UNKNOWN
    parts = match[1].strip().removesuffix(",").split(",")
    if len(parts) > MAX_EXPANSION:
        return UNKNOWN
    zones = {}
    for part in parts:
        literal = re.fullmatch(r'"((?:[a-z0-9][a-z0-9-]{0,62}\.)+[a-z]{2,63})"', part.strip())
        if not literal or len(literal[1]) > 253:
            return UNKNOWN
        zones[literal[1]] = literal[1]
    return zones


def parse(folder):
    files = {}
    for path in sorted((ROOT / folder).glob("*.tf")):
        source = path.read_text(encoding="utf-8-sig")
        doc = hcl2.loads(source)
        for block in doc.get("locals", []):
            if str(block.get("private_dns_zones", "")).startswith("${toset(["):
                block["private_dns_zones"] = _literal_dns_zones(source)
        files[path.name] = doc
    return files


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
    if expr == "coalesce(each.value.throughput, var.default_throughput)":
        # Terraform uses the fallback for an omitted optional field, never for an
        # expression that we could not resolve.
        value = lookup("each.value.throughput", env)
        return lookup("var.default_throughput", env) if value is None else value
    if expr == "{for name , node in var.region.nodes : name => node if node.underlayIpId == null}":
        nodes = lookup("var.region.nodes", env)
        if (
            isinstance(nodes, dict)
            and len(nodes) <= MAX_EXPANSION
            and all(
                isinstance(v, dict) and v.get("underlayIpId", UNKNOWN) is not UNKNOWN
                for v in nodes.values()
            )
        ):
            return {k: v for k, v in nodes.items() if v["underlayIpId"] is None}
        return UNKNOWN
    # Inside a conditional, python-hcl2 renders the two literal lists with
    # single quotes. An unknown create flag must not provision either branch.
    if expr == "toset(var.create_foundry_endpoint ? ['sites', 'account'] : ['sites'])":
        flag = lookup("var.create_foundry_endpoint", env)
        if not isinstance(flag, bool):
            return UNKNOWN
        return {"sites": "sites", "account": "account"} if flag else {"sites": "sites"}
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


def _cosmos_containers(databases):
    """Project the reviewed nested database/container map without guessing counts."""
    if not isinstance(databases, dict) or len(databases) > MAX_EXPANSION:
        return UNKNOWN
    result = {}
    for db_key, db in databases.items():
        children = db.get("containers") if isinstance(db, dict) else None
        if not isinstance(db_key, str) or not isinstance(children, dict):
            return UNKNOWN
        for name, child in children.items():
            key = f"{db_key}/{name}"
            if (
                not isinstance(name, str)
                or not isinstance(child, dict)
                or key in result
                or len(result) >= MAX_EXPANSION
            ):
                return UNKNOWN
            result[key] = {
                "key": key,
                "db_key": db_key,
                "container_key": name,
                "partition_key": child.get("partition_key"),
                "throughput": resolve(child.get("throughput"), {}),
            }
    return result


def resolve(value, env):
    if isinstance(value, list):
        return [resolve(item, env) for item in value]
    if isinstance(value, dict):
        return {k: resolve(v, env) for k, v in value.items()}
    if not isinstance(value, str) or "${" not in value:
        return value
    if (
        value
        == (
            "${{for pair in flatten([for zone_key , zone in azurerm_private_dns_zone.zones : "
            '[for i , spoke_id in var.spoke_vnet_ids : {"key": "${zone_key}-spoke-${i}", '
            '"zone_key": "${zone_key}", "zone": "${zone}", "spoke_id": "${spoke_id}"}]]) '
            ": pair.key => pair}}"
        )
        and lookup("var.spoke_vnet_ids", env) == []
    ):
        return {}
    if value == (
        "${{for pair in flatten([for db_key , db in var.databases : [for c_key , c in "
        'db.containers : {"key": "${db_key}/${c_key}", "db_key": "${db_key}", '
        '"container_key": "${c_key}", "partition_key": "${c.partition_key}", '
        '"throughput": "${c.throughput}"}]]) : pair.key => pair}}'
    ):
        return _cosmos_containers(lookup("var.databases", env))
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


def _example_input(key, value, optional_underlay=False):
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
        if key == "stamps" and value.keys() == {"primary", "secondary"}:
            # Keep only regions after confirming two distinct Azure public IP targets.
            ips, stamps = set(), {}
            for name, stamp in value.items():
                if not isinstance(stamp, dict) or not region(stamp.get("region")):
                    return UNKNOWN
                target = stamp.get("gateway_public_ip_id")
                if not isinstance(target, str) or not re.fullmatch(
                    r"(?i)/subscriptions/[0-9a-f-]{36}/resourceGroups/[\w.-]+/"
                    r"providers/Microsoft\.Network/publicIPAddresses/[\w.-]+",
                    target,
                ):
                    return UNKNOWN
                ips.add(target.lower())
                stamps[name] = {"region": region(stamp["region"])}
            if len(ips) == len({s["region"] for s in stamps.values()}) == 2:
                return stamps
            return UNKNOWN
        if key in ("regions", "settings"):
            sites = {k: value.get(k) for k in ("primary", "secondary")}
            if key == "regions" and set(value) != set(sites):
                return UNKNOWN
            if all(isinstance(s, dict) and region(s.get("location")) for s in sites.values()):
                locations = {k: {"location": s["location"]} for k, s in sites.items()}
                if len({region(s["location"]) for s in locations.values()}) == 2:
                    return locations
            # Project only the Atlas fixture's supported Azure location. Never
            # propagate the project, subnet, or other customer identifiers.
            if (
                key == "settings"
                and not value.keys() & sites.keys()
                and value.get("region") in ("eastus2", "westeurope")
            ):
                return {"region": value["region"]}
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
                if optional_underlay:
                    for name, node in nodes.items():
                        # Keep only whether the node needs a new public IP.
                        existing = node.get("underlayIpId")
                        if existing is None:
                            projected["nodes"][name]["underlayIpId"] = None
                        elif (
                            isinstance(existing, str) and existing.strip() and "${" not in existing
                        ):
                            projected["nodes"][name]["underlayIpId"] = "existing"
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


def _read_department_networks(folder):
    """Read only the named topology, retaining network keys and appliance presence."""
    path = ROOT / folder / "../topology.json"
    expected = ROOT.resolve() / "networking/virtual-wan/department-routing/topology.json"

    def unique(pairs):
        obj = dict(pairs)
        if len(obj) != len(pairs):
            raise ValueError("Duplicate topology key")
        return obj

    try:
        if path.resolve() != expected or path.stat().st_size > 1_000_000:
            return UNKNOWN
        doc = json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique)
    except (OSError, ValueError, RecursionError):
        return UNKNOWN
    nets = doc.get("networks") if isinstance(doc, dict) else None
    if not isinstance(nets, dict) or not 0 < len(nets) <= MAX_EXPANSION:
        return UNKNOWN
    result = {}
    for name, spec in nets.items():
        if (
            not re.fullmatch(r"[A-Za-z][\w-]{0,63}", name)
            or not isinstance(spec, dict)
            or spec.get("department") not in ("ot", "it")
        ):
            return UNKNOWN
        result[name] = {"department": spec["department"]}
        if "appliance" in spec:
            if not isinstance(spec["appliance"], str) or not spec["appliance"].strip():
                return UNKNOWN
            result[name]["appliance"] = UNKNOWN
    return result


def _department_locals(folder, local, used):
    """Project the supported membership filters without retaining IP addresses."""
    if (
        local.get("topology") != '${jsondecode(file("${path.module}/../topology.json"))}'
        or local.get("networks") != "${local.topology.networks}"
    ):
        return
    nets = _read_department_networks(folder)
    if nets is UNKNOWN:
        return
    used.append("../topology.json#networks")
    local["networks"] = nets
    loop = "${{for k , n in local.networks : k => n if "
    if local.get("appliances") == loop + "can(n.appliance)}}":
        local["appliances"] = {k: v for k, v in nets.items() if "appliance" in v}
    if local.get("connections") == loop + 'k == "otTransit" || n.department == "it"}}':
        local["connections"] = {
            k: v for k, v in nets.items() if k == "otTransit" or v["department"] == "it"
        }
    if local.get("spokes") != loop + "!can(n.appliance)}}":
        return
    spokes = {k: v for k, v in nets.items() if "appliance" not in v}
    local["spokes"] = spokes
    # Compare the parsed form. The parser rewrites quoted interpolated map keys.
    pairs = hcl2.loads("""
        pairs = merge([for k, n in local.spokes : {
          "${k}-to-inspection" = { from = k, to = "${n.department}Transit" }
          "inspection-to-${k}" = { from = "${n.department}Transit", to = k }
        }]...)
    """)
    if local.get("pairs") != pairs["pairs"] or 2 * len(spokes) > MAX_EXPANSION:
        return
    links = {}
    for key, node in spokes.items():
        peer = node["department"] + "Transit"
        if peer not in nets or "appliance" not in nets[peer]:
            return
        links[key + "-to-inspection"] = {"from": key, "to": peer}
        links["inspection-to-" + key] = {"from": peer, "to": key}
    if len(links) == 2 * len(spokes):
        local["pairs"] = links


def _dual_stack_locals(local, variables):
    """Only the literal roles and optional probe switch determine instance keys."""
    loops = hcl2.loads("""
        networks = { for index, role in ["hub", "spoke"] : role => {
          ipv4 = cidrsubnet(var.ipv4_cidr, 4, index)
          ipv6 = cidrsubnet(var.ipv6_cidr, 8, index)
        } }
        subnets = { for role, net in local.networks : role => {
          ipv4 = cidrsubnet(net.ipv4, 4, 0)
          ipv6 = cidrsubnet(net.ipv6, 8, 0)
        } }
        probes = { for role, subnet in local.subnets : role => {
          ipv4 = cidrhost(subnet.ipv4, 10)
          ipv6 = cidrhost(subnet.ipv6, 10)
        } if trimspace(var.probe_ssh_public_key) != "" }
    """)
    if local.get("networks") != loops["networks"]:
        return
    local["networks"] = {"hub": {}, "spoke": {}}
    if local.get("subnets") != loops["subnets"]:
        return
    local["subnets"] = local["networks"]
    switch = variables.get("probe_ssh_public_key")
    if local.get("probes") == loops["probes"] and isinstance(switch, str) and "${" not in switch:
        local["probes"] = local["subnets"] if switch.strip() else {}


def _cosmos_locations(attrs, detail):
    """Expand only the direct passthrough of declared failover locations."""
    template = {
        key: "${geo_location.value." + key + "}"
        for key in ("location", "failover_priority", "zone_redundant")
    }
    for raw, block in zip(attrs.get("dynamic", []), detail.get("dynamic", [])):
        geo = raw.get("geo_location", {})
        targets = block.get("geo_location", {}).get("for_each")
        if (
            set(geo) == {"for_each", "content"}
            and geo["content"] == [template]
            and isinstance(targets, list)
            and len(targets) <= MAX_EXPANSION
            and all(isinstance(v, dict) for v in targets)
        ):
            detail.setdefault("geo_location", []).extend(targets)
            block["geo_location"]["for_each"] = []


def _cosmos_links(attrs, detail):
    """Retain the ownership of a shared database even when its name is computed."""
    for field in ("account_name", "database_name"):
        match = re.fullmatch(
            r"\$\{(azurerm_cosmosdb_(?:account|sql_database)\.[\w-]+)\.name\}",
            str(attrs.get(field)),
        )
        if match:
            detail[field + "_ref"] = match[1]


def _queue_links(attrs, detail):
    """Keep the destination references when the resource names cannot be resolved."""
    endpoints = attrs.get("storage_queue_endpoint")
    if not isinstance(endpoints, list) or len(endpoints) != 1 or not isinstance(endpoints[0], dict):
        return
    for key, value, kind, suffix in (
        ("topic_ref", attrs.get("scope"), "eventgrid_topic", "id"),
        ("account_ref", endpoints[0].get("storage_account_id"), "storage_account", "id"),
        ("queue_ref", endpoints[0].get("queue_name"), "storage_queue", "name"),
    ):
        match = re.fullmatch(rf"\$\{{(azurerm_{kind}\.[\w-]+)\.{suffix}\}}", str(value))
        if match:
            detail[key] = match[1]


def _sql_links(kind, attrs, detail):
    """A computed ID cannot prove that a second database copy will be provisioned."""

    def ref(value):
        match = re.fullmatch(r"\$\{(azurerm_mssql_\w+\.[\w-]+)\.id\}", str(value))
        return match[1] if match else None

    detail["source_server"] = ref(attrs.get("server_id"))
    if kind == "azurerm_mssql_failover_group":
        databases = attrs.get("databases")
        if isinstance(databases, list):
            detail["database_refs"] = [ref(db) for db in databases]
        detail["partners"] = [ref(b.get("id")) for b in attrs.get("partner_server", [])]


def _registry_replicas(attrs, detail):
    """Project only a direct iteration over location names into static replica blocks."""
    dynamic = attrs.get("dynamic")
    if "georeplications" in attrs or not isinstance(dynamic, list) or len(dynamic) != 1:
        return
    block = dynamic[0].get("georeplications") if isinstance(dynamic[0], dict) else None
    if not isinstance(block, dict) or set(block) != {"for_each", "content"}:
        return
    content = block["content"]
    locations = detail["dynamic"][0]["georeplications"]["for_each"]
    if (
        isinstance(content, list)
        and len(content) == 1
        and isinstance(content[0], dict)
        and content[0].get("location") == "${georeplications.value}"
        and isinstance(locations, list)
        and len(locations) <= MAX_EXPANSION
    ):
        detail["georeplications"] = [{"location": location} for location in locations]
        del detail["dynamic"]


def extract(case, folder, files, *, example_override=None):
    variables, local, blocks = {}, {}, []
    if example_override is not None and (
        Path(example_override).name != example_override
        or not example_override.endswith(".tfvars.example")
    ):
        raise ValueError("Expected a local Terraform example filename")
    example = ROOT / folder / (example_override or "terraform.tfvars.example")
    if example_override is not None and not example.is_file():
        raise FileNotFoundError(example)
    inputs = hcl2.loads(example.read_text(encoding="utf-8-sig")) if example.is_file() else {}
    optional_underlay = False
    for name, data in files.items():
        for b in data.get("variable", []):
            for k, spec in b.items():
                variables[k] = spec.get("default", UNKNOWN)
                if example_override is not None and k in inputs:
                    variables[k] = inputs[k]
                # Terraform populates omitted optional fields in object defaults.
                shape = str(spec.get("type", ""))
                if k == "region" and case == "networking/azure-route-server/routed-appliances":
                    optional_underlay = '"underlayIpId": "${optional(string)}"' in shape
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
    for k, v in inputs.items():
        if k in variables and (example_override is not None or variables[k] is UNKNOWN):
            if variables[k] is UNKNOWN:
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
                if (
                    case == "networking/front-door-private-link/aks-gateway/edge"
                    and key == "private_link_region"
                ):
                    projected = val if region(val) else UNKNOWN
                elif (
                    case == "networking/expressroute-vpn-coexist/private-peering"
                    and key == "bandwidth_mbps"
                    and type(val) is int
                    and val == 200
                ):
                    projected = val
                else:
                    projected = _example_input(key, val, optional_underlay)
                if projected is not UNKNOWN:
                    variables[key] = projected
                    used.append(f"tests/{tests[0].name}#{key}")
                    if ref:
                        used.append(f"{ref}#{key}")
        for provider in fixture.get("mock_provider", []):
            for mock in provider.get("azurerm", {}).get("mock_data", []):
                for kind, source in (
                    ("azurerm_resource_group", "resource group"),
                    ("azurerm_service_plan", "service plan"),
                ):
                    location = mock.get(kind, {}).get("defaults", {}).get("location")
                    if not region(location):
                        continue
                    labels = [
                        label
                        for doc in files.values()
                        for block in doc.get("data", [])
                        for label in block.get(kind, {})
                    ]
                    if labels:
                        env.setdefault("data", {})[kind] = {
                            label: {"location": location} for label in labels
                        }
                        used.append(f"tests/{tests[0].name}#mock {source} location")
    if case == "networking/virtual-wan/department-routing":
        _department_locals(folder, local, used)
    if case == "networking/ipv6-dual-stack":
        _dual_stack_locals(local, variables)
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
            if kind == "azurerm_cosmosdb_account":
                _cosmos_locations(attrs, detail)
            if kind in ("azurerm_cosmosdb_sql_database", "azurerm_cosmosdb_sql_container"):
                _cosmos_links(attrs, detail)
            if kind == "azurerm_eventgrid_event_subscription":
                _queue_links(attrs, detail)
            if kind in ("azurerm_mssql_database", "azurerm_mssql_failover_group"):
                _sql_links(kind, attrs, detail)
            if kind == "azurerm_container_registry":
                _registry_replicas(attrs, detail)
            if (
                kind == "azurerm_traffic_manager_external_endpoint"
                and attrs.get("target") == "${azurerm_cdn_frontdoor_endpoint.main.host_name}"
            ):
                # Preserve proof of an Azure service target without retaining a hostname.
                profile = re.fullmatch(
                    r'\$\{(azurerm_traffic_manager_profile\.\w+(?:\["\w+"\])?)\.id\}',
                    str(attrs.get("profile_id")),
                )
                if profile:
                    detail["front_door_monitor_profile"] = profile[1]
            place = region(detail.get("location"))
            if (
                kind == "azurerm_traffic_manager_azure_endpoint"
                and attrs.get("for_each") == "${var.stamps}"
                and attrs.get("target_resource_id") == "${each.value.gateway_public_ip_id}"
                and attrs.get("profile_id")
                == '${azurerm_traffic_manager_profile.dns["regional"].id}'
                and any(ref.endswith(".tftest.hcl#stamps") for ref in used)
            ):
                detail["regional_gateway"] = True
                place = value["region"]
            keypart = "[" + json.dumps(key) + "]" if indexed else ""
            if kind in ("azurerm_storage_share", "azurerm_storage_queue"):
                parent = re.fullmatch(
                    r"\$\{(azurerm_storage_account\.\w+)(\[each\.key\])?\.id\}",
                    str(attrs.get("storage_account_id")),
                )
                if parent and (indexed or not parent[2]):
                    detail["account_address"] = parent[1] + (keypart if parent[2] else "")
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
