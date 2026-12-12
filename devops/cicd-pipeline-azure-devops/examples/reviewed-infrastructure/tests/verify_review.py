"""Run real saved Terraform apply, detached RSA verification and Bicep snapshots without a tenant."""
import argparse
import base64
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
from types import SimpleNamespace
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import review

SUB = "00000000-0000-0000-0000-000000000001"
REV = "a" * 40


def run(*args, failure=None):
    result = subprocess.run([str(a) for a in args], capture_output=True, text=True)
    if failure is None:
        assert not result.returncode, (result.stdout, result.stderr)
    else:
        assert result.returncode and failure.lower() in (result.stdout + result.stderr).lower(), (failure, result.stdout, result.stderr)
    return result.stdout


def execute(tools, scratch):
    private, public = scratch / "key.pem", scratch / "pub.pem"
    run(tools.openssl, "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048", "-out", private)
    run(tools.openssl, "pkey", "-in", private, "-pubout", "-out", public)

    def sign(bundle):
        run(tools.openssl, "dgst", "-sha256", "-sign", private, "-out", bundle / "manifest.sig", bundle / "manifest.json")

    fixture = scratch / "fixture-policy.json"
    fixture.write_text(json.dumps({"terraform": {"terraform_data": {"input.approved": True}}}))
    for environment in ["staging", "production"]:
        work = scratch / environment
        bundle = scratch / ("release-" + environment)
        work.mkdir()
        bundle.mkdir()
        (work / "main.tf").write_text('variable "approved" {type=bool}\nvariable "label" {type=string}\nresource "terraform_data" "record" { input = { approved=var.approved, label=var.label } }\noutput "served" { value=terraform_data.record.output.label }')
        tf = [tools.terraform, f"-chdir={work}"]
        scope = f"/subscriptions/{SUB}/resourceGroups/rg-{environment}"
        options = ["--engine", "terraform", "--bundle", bundle, "--root", work, "--policy", fixture, "--environment", environment,
                   "--scope", scope, "--build", "collection/project/1/12", "--revision", REV, "--terraform", tools.terraform,
                   "--openssl", tools.openssl, "--public-key", public]
        def gate(action, *extra, failure=None):
            run(sys.executable, ROOT / "review.py", action, *options, *extra, failure=failure)
        def plan(label, approved="true"):
            run(*tf, "plan", "-input=false", "-no-color", "-var", "approved=" + approved, "-var", "label=" + label,
                "-out=" + str(bundle / "plan.tfplan"))
        run(*tf, "init", "-input=false", "-no-color")
        plan(environment, "false")
        gate("prepare", failure="Policy violation")
        assert not (bundle / "manifest.json").exists()
        plan(environment)
        gate("prepare")
        gate("apply", failure="manifest.sig")
        sign(bundle)
        gate("check")
        gate("verify", "--environment", "another", failure="target changed")
        gate("verify", "--revision", "b" * 40, failure="target changed")
        gate("verify", "--build", "another-run", failure="target changed")
        original = {f: (bundle / f).read_bytes() for f in ["plan.tfplan", "review.txt", "manifest.json", "manifest.sig"]}
        (bundle / "review.txt").write_text("a different review")
        gate("apply", failure="human-readable review")
        (bundle / "review.txt").write_bytes(original["review.txt"])
        plan("substituted")
        gate("prepare")
        gate("apply", failure="verification failure")
        for name, data in original.items():
            (bundle / name).write_bytes(data)
        assert not (work / "terraform.tfstate").exists()
        gate("apply")
        assert run(*tf, "output", "-raw", "served") == environment
        gate("apply", failure="stale")
    print("Verified two isolated Terraform environments, actual signed plan applies, policy denial, revision/run/target binding, substitution, edited review, missing signature and native stale-state protection.")

    bundle = scratch / "arm"
    bundle.mkdir()
    workspace = f"/subscriptions/{SUB}/resourceGroups/logs/providers/Microsoft.OperationalInsights/workspaces/audit"
    scope = f"/subscriptions/{SUB}/resourceGroups/rg-staging"
    run(tools.bicep, "build", ROOT / "bicep/main.bicep", "--outfile", bundle / "template.json")
    inputs = {"storageName": "reviewstoretest", "location": "eastus", "workspaceId": workspace}
    (bundle / "parameters.json").write_text(json.dumps({"parameters": {k: {"value": v} for k, v in inputs.items()}}))
    params = bundle / "case.bicepparam"
    params.write_text("using './template.json'\n" + "".join(f"param {k} = '{v}'\n" for k, v in inputs.items()))
    run(tools.bicep, "snapshot", params, "--mode", "overwrite", "--subscription-id", SUB, "--resource-group", "rg-staging", "--location", "eastus")
    snapshot = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
    assert not snapshot["diagnostics"] and len(snapshot["predictedResources"]) == 2
    resources = snapshot["predictedResources"]
    assert any(r["type"].lower() == "microsoft.storage/storageaccounts" and r["identity"]["type"] == "SystemAssigned" for r in resources)
    assert any(r["type"].lower() == "microsoft.insights/diagnosticsettings" and r["properties"]["workspaceId"] == workspace for r in resources)
    whatif = {"changes": [{"resourceId": r["id"], "changeType": "Create", "after": r} for r in resources]}
    args = SimpleNamespace(bundle=bundle, environment="staging", scope=scope, build="collection/project/1/12", revision=REV, engine="arm",
                           terraform=tools.terraform, root=ROOT / "terraform", key_id=None, policy=ROOT / "policy.json",
                           openssl=tools.openssl, public_key=public, current_what_if=None, action="prepare")
    def write_plan(result):
        (bundle / "what-if.json").write_text(json.dumps(result))
    def rejects(fn, message):
        try:
            fn()
        except ValueError as exc:
            assert message in str(exc), str(exc)
        else:
            raise AssertionError("Expected " + message)
    denied = deepcopy(whatif)
    storage = next(c for c in denied["changes"] if c["after"]["type"].lower() == "microsoft.storage/storageaccounts")
    storage["after"]["properties"]["publicNetworkAccess"] = "Enabled"
    write_plan(denied)
    rejects(lambda: review.main(args), "Policy violation")
    write_plan(whatif)
    review.main(args)
    args.action = "sign"
    args.key_id = "https://fixture.vault.azure.net/keys/review/" + "a" * 32
    def key_vault(*command):
        assert command[:2] == ("az", "rest") and args.key_id + "/sign?api-version=7.4" in command
        request = json.loads(command[command.index("--body") + 1])
        encoded = request["value"]
        sha = base64.urlsafe_b64decode(encoded + "=" * (-len(encoded) % 4))
        assert request["alg"] == "RS256" and sha == hashlib.sha256((bundle / "manifest.json").read_bytes()).digest()
        digest_file = scratch / "digest.bin"
        digest_file.write_bytes(sha)
        raw = subprocess.check_output([tools.openssl, "pkeyutl", "-sign", "-pkeyopt", "digest:sha256", "-inkey", str(private), "-in", str(digest_file)])
        return json.dumps({"kid": args.key_id, "value": base64.urlsafe_b64encode(raw).decode().rstrip("=")}).encode()
    with patch.object(review, "run", side_effect=key_vault):
        review.main(args)
    args.action = "apply"
    real_run = subprocess.run
    applied = []
    def azure_create(command, **kwargs):
        if command[:3] == ["az", "deployment", "group"]:
            assert command[3] == "create"
            applied.append(command)
            return
        return real_run(command, **kwargs)
    def simulated_cloud(result):
        with patch.object(review, "run", return_value=json.dumps(result).encode()) as fresh, patch.object(review.subprocess, "run", side_effect=azure_create):
            review.main(args)
            assert fresh.call_args.args[:4] == ("az", "deployment", "group", "what-if")
    drift = deepcopy(whatif)
    drift["changes"][0]["changeType"] = "Modify"
    rejects(lambda: simulated_cloud(drift), "drifted")
    assert not applied
    simulated_cloud(whatif)
    assert len(applied) == 1 and str(bundle / "template.json") in applied[0] and "@" + str(bundle / "parameters.json") in applied[0]
    (bundle / "parameters.json").write_text("{}")
    rejects(lambda: simulated_cloud(whatif), "target changed")
    assert len(applied) == 1
    print("Verified compiled Bicep resources and signed ARM inputs, public-storage rejection, drift refusal and the guarded incremental deployment command with simulated Azure responses.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--terraform", default="terraform")
    p.add_argument("--bicep", default="bicep")
    p.add_argument("--openssl", default="openssl")
    with tempfile.TemporaryDirectory() as temp:
        execute(p.parse_args(), Path(temp))
