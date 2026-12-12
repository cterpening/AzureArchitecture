"""Generate or recheck a reviewable, environment-bound IaC release manifest before signing or applying."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import subprocess

FILES = {"terraform": ("plan.tfplan", "review.txt"), "arm": ("template.json", "parameters.json", "what-if.json")}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def stable(value):
    return (json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n").encode()


def run(*args, **kwargs):
    return subprocess.check_output([str(x) for x in args], **kwargs)


def governed(kind, after, rules):
    if kind not in rules or not isinstance(after, dict):
        raise ValueError("Unapproved resource type or unresolved configuration: " + kind)
    for key, expected in rules[kind].items():
        obj = after
        for part in key.split("."):
            if not isinstance(obj, dict) or part not in obj:
                raise ValueError("Policy property unknown: " + kind + "." + key)
            obj = obj[part]
        if type(obj) is not type(expected) or obj != expected:
            raise ValueError("Policy violation: " + kind + "." + key)


def terraform_changes(plan, rules, group):
    if plan.get("errored") or plan.get("complete") is False or plan.get("deferred_changes"):
        raise ValueError("Incomplete Terraform plan")
    changes = []
    for item in plan.get("resource_changes", []):
        change = item["change"]
        actions = change["actions"]
        if actions not in (["create"], ["update"], ["no-op"]):
            raise ValueError("Unapproved Terraform action: " + str(actions))
        kind, after = item["type"], change["after"]
        governed(kind, after, rules)
        if "resource_group_name" in after and after["resource_group_name"].lower() != group.lower():
            raise ValueError("Planned resource group differs from the target")
        changes.append({"address": item["address"], "actions": actions})
    if not changes:
        raise ValueError("Expected a nonempty reviewed stack")
    return sorted(changes, key=lambda x: x["address"])


def arm_changes(result, rules, scope):
    body = result.get("properties", result)
    if "error" in result or "error" in body or "changes" not in body:
        raise ValueError("Azure what-if returned no usable resource changes")
    changes, governed_count = [], 0
    for entry in body["changes"]:
        action, resource = entry["changeType"], entry["resourceId"].lower()
        if not resource.startswith(scope.lower() + "/providers/"):
            raise ValueError("What-if resource is outside the target resource group")
        if action not in ("Ignore", "Create", "Modify", "NoChange"):
            raise ValueError("Unapproved Azure what-if action: " + action)
        if action != "Ignore":
            parts = resource.rsplit("/providers/", 1)[1].split("/")
            kind = "/".join([parts[0]] + parts[1::2])
            if action == "NoChange" and entry.get("after") is None:
                if kind not in rules:
                    raise ValueError("Unapproved resource type: " + kind)
            else:
                governed(kind, entry.get("after"), rules)
            governed_count += 1
        changes.append({"resource": resource, "action": action, "change": entry})
    if not governed_count:
        raise ValueError("Expected a nonempty reviewed stack")
    return sorted(changes, key=lambda x: x["resource"])


def evaluate(args, observed=None):
    bundle, engine = args.bundle, args.engine
    policy = json.loads(args.policy.read_bytes())
    if not re.fullmatch(r"/subscriptions/[0-9a-fA-F-]{36}/resourceGroups/[^/]+", args.scope, re.I):
        raise ValueError("Expected the target Azure resource-group ID")
    if engine == "terraform":
        show = [args.terraform, f"-chdir={args.root.resolve()}", "show"]
        result = json.loads(run(*show, "-json", bundle.resolve() / "plan.tfplan"))
        changes = terraform_changes(result, policy[engine], args.scope.split("/")[-1])
        summary = run(*show, "-no-color", bundle.resolve() / "plan.tfplan").replace(b"\r\n", b"\n")
        if args.action == "prepare":
            (bundle / "review.txt").write_bytes(summary)
        elif (bundle / "review.txt").read_bytes() != summary:
            raise ValueError("The human-readable review differs from the saved Terraform plan")
    else:
        changes = arm_changes(json.loads((observed or bundle / "what-if.json").read_bytes()), policy[engine], args.scope)
    return {"format": 1, "engine": engine, "build": args.build, "revision": args.revision,
            "environment": args.environment, "scope": args.scope.lower(), "policy_sha256": digest(args.policy.read_bytes()),
            "files": {name: digest((bundle / name).read_bytes()) for name in FILES[engine]}, "changes": changes}


def verify_signature(args):
    subprocess.run([args.openssl, "dgst", "-sha256", "-verify", str(args.public_key), "-signature",
                    str(args.bundle / "manifest.sig"), str(args.bundle / "manifest.json")], check=True)


def main(args):
    manifest = args.bundle / "manifest.json"
    if args.action in {"verify", "apply"}:
        if not args.public_key:
            raise ValueError("Use the review key from the protected environment")
        verify_signature(args)
    reviewed = stable(evaluate(args))
    if args.action == "prepare":
        manifest.write_bytes(reviewed)
        return
    if manifest.read_bytes() != reviewed:
        raise ValueError("The reviewed manifest, payload, policy or target changed")
    target = args.scope.split("/")
    deployment = ["az", "deployment", "group"]
    azure_args = ["--subscription", target[2], "--resource-group", target[4], "--mode", "Incremental",
                  "--template-file", str(args.bundle / "template.json"), "--parameters", "@" + str(args.bundle / "parameters.json")]
    if args.engine == "arm" and args.action == "apply":
        current = json.loads(run(*deployment, "what-if", *azure_args, "--result-format", "FullResourcePayloads", "--no-pretty-print", "--output", "json"))
        stored = json.loads(manifest.read_bytes())
        rules = json.loads(args.policy.read_bytes())["arm"]
        if arm_changes(current, rules, args.scope) != stored["changes"]:
            raise ValueError("The target has drifted since the reviewed what-if")
    elif args.engine == "arm" and args.current_what_if and stable(evaluate(args, args.current_what_if)) != reviewed:
        raise ValueError("The target has drifted since the reviewed what-if")
    if args.action == "sign":
        if not re.fullmatch(r"https://[a-z0-9-]+[.]vault[.]azure[.]net/keys/[A-Za-z0-9-]+/[0-9a-fA-F]{32}", args.key_id or ""):
            raise ValueError("A version-pinned Key Vault RSA key is required")
        encoded = base64.urlsafe_b64encode(hashlib.sha256(reviewed).digest()).decode().rstrip("=")
        signature = json.loads(run("az", "rest", "--method", "post", "--resource", "https://vault.azure.net",
                                   "--url", args.key_id + "/sign?api-version=7.4", "--body",
                                   json.dumps({"alg": "RS256", "value": encoded}), "--output", "json"))
        if signature["kid"].lower() != args.key_id.lower():
            raise ValueError("Key Vault signed with an unexpected key")
        value = signature["value"]
        (args.bundle / "manifest.sig").write_bytes(base64.urlsafe_b64decode(value + "=" * (-len(value) % 4)))
    if args.action == "apply":
        if args.engine == "terraform":
            subprocess.run([args.terraform, f"-chdir={args.root.resolve()}", "apply", "-input=false", str(args.bundle.resolve() / "plan.tfplan")], check=True)
        else:
            subprocess.run([*deployment, "create", *azure_args, "--output", "none"], check=True)
    print("Verified the reviewed deployment for " + args.environment + " at " + args.revision)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("action", choices=["prepare", "check", "sign", "verify", "apply"])
    p.add_argument("--engine", choices=list(FILES), required=True)
    p.add_argument("--bundle", type=Path, required=True)
    p.add_argument("--root", type=Path, required=True)
    p.add_argument("--policy", type=Path, required=True)
    p.add_argument("--revision", required=True)
    p.add_argument("--build", required=True)
    p.add_argument("--environment", required=True)
    p.add_argument("--scope", required=True)
    p.add_argument("--current-what-if", type=Path)
    p.add_argument("--public-key", type=Path)
    p.add_argument("--key-id")
    p.add_argument("--terraform", default="terraform")
    p.add_argument("--openssl", default="openssl")
    main(p.parse_args())
