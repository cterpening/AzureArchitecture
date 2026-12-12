"""Check an activated and replicated HSM, and optionally grant the two SQL identities per-key access."""
import argparse
import base64
from datetime import datetime, timezone
import json
from pathlib import Path
import subprocess
from uuid import UUID, uuid5, NAMESPACE_URL

ROLE = "33413926-3206-4cdd-b39a-83574fe37a17"


def azure(*args):
    output = subprocess.check_output(["az", *args, "--only-show-errors", "--output", "json"], text=True)
    return json.loads(output) if output.strip() else None


def check_pool(settings, pool, regions):
    p = pool["properties"]
    if (pool["name"].lower() != settings["hsm"].lower() or p.get("publicNetworkAccess") != "Disabled" or
            not p.get("enablePurgeProtection") or not p.get("enableSoftDelete") or
            p.get("provisioningState") != "Succeeded"):
        raise ValueError("Select the provisioned, private Managed HSM with soft-delete and purge protection enabled.")
    ready = {r["name"].lower().replace(" ", "") for r in regions if r.get("provisioningState") == "Succeeded"}
    needed = {settings[site]["location"].lower().replace(" ", "") for site in ("primary", "secondary")}
    if len(needed) != 2 or not needed.issubset(ready):
        raise ValueError("Both SQL regions need a fully provisioned Managed HSM pool replica.")


def check_key(uri, key):
    jwk, attributes = key["key"], key["attributes"]
    modulus = base64.urlsafe_b64decode(jwk.get("n", "") + "===")
    def instant(value):
        return (datetime.fromtimestamp(value, timezone.utc) if isinstance(value, (int, float))
                else datetime.fromisoformat(value.replace("Z", "+00:00")))
    now = datetime.now(timezone.utc)
    start = attributes.get("notBefore", attributes.get("nbf"))
    end = attributes.get("expires", attributes.get("exp"))
    if (jwk["kid"].lower() != uri.lower() or jwk["kty"] != "RSA-HSM" or
            int.from_bytes(modulus, "big").bit_length() not in (2048, 3072) or not attributes.get("enabled") or
            (start and instant(start) > now) or (end and instant(end) <= now) or
            not {"wrapKey", "unwrapKey"}.issubset(jwk.get("keyOps", jwk.get("key_ops", [])))):
        raise ValueError("Each retained version must be an enabled 2048- or 3072-bit RSA-HSM wrapping key at the expected URI.")


def has_grant(assignments, principal, scope):
    for row in assignments:
        p = row.get("properties", row)
        if (p.get("roleDefinitionId", "").rsplit("/", 1)[-1].lower() == ROLE and
                p.get("principalId", "").lower() == principal.lower() and p.get("scope", "").lower() == scope.lower()):
            return True
    return False


def run(settings, grant=False, cli=azure, pool_only=False):
    name = settings["hsm"]
    scope = "/keys/" + settings["key_name"]
    subscription = cli("account", "show")["id"]
    hsm_id = f"/subscriptions/{subscription}/resourceGroups/{settings['hsm_group']}/providers/Microsoft.KeyVault/managedHSMs/{name}"
    pool = cli("resource", "show", "--ids", hsm_id, "--api-version", "2024-11-01")
    check_pool(settings, pool, cli("keyvault", "region", "list", "--hsm-name", name))
    for version in settings["versions"]:
        uri = f"https://{name}.managedhsm.azure.net{scope}/{version}"
        check_key(uri, cli("keyvault", "key", "show", "--id", uri))
    if pool_only:
        return {"hsm": name, "regions": [settings[s]["location"] for s in ("primary", "secondary")], "key_versions": len(settings["versions"])}
    principals = {}
    for site in ("primary", "secondary"):
        identity = cli("identity", "show", "-g", settings["resource_group"], "-n", settings[site]["name"] + "-tde")
        principals[site] = str(UUID(identity["principalId"]))
    if len(set(principals.values())) != 2:
        raise ValueError("The primary and secondary managed instances need their distinct regional identities.")
    for site, principal in principals.items():
        args = ["--hsm-name", name, "--scope", scope, "--assignee-object-id", principal]
        if has_grant(cli("keyvault", "role", "assignment", "list", *args), principal, scope):
            continue
        if not grant:
            raise ValueError(f"{site} lacks the Managed HSM Crypto Service Encryption User grant at {scope}.")
        assignment = str(uuid5(NAMESPACE_URL, "|".join([hsm_id.lower(), scope.lower(), principal, ROLE])))
        cli("keyvault", "role", "assignment", "create", *args, "--role", ROLE, "--name", assignment)
    return principals


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("settings", type=Path)
    operation = parser.add_mutually_exclusive_group()
    operation.add_argument("--pool-only", action="store_true", help="Check the pool and keys before preparing regional endpoints and identities.")
    operation.add_argument("--grant", action="store_true", help="Grant the two regional SQL identities local HSM access to this key.")
    args = parser.parse_args()
    config = json.loads(args.settings.read_text(encoding="utf-8-sig"))["settings"]
    print(json.dumps(run(config, args.grant, pool_only=args.pool_only), indent=2))
