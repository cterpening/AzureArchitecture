"""Render a resource-version-checked OpenShift OAuth update for one tenant without removing other providers."""
import argparse
import json
from pathlib import Path
from uuid import UUID


def configure(existing, tenant, client, secret_name):
    if existing.get("kind") != "OAuth" or existing["metadata"].get("name") != "cluster" or not existing["metadata"].get("resourceVersion"):
        raise ValueError("Export the live cluster OAuth resource, including its resourceVersion.")
    name = "finance-entra"
    providers = list(existing.get("spec", {}).get("identityProviders", []))
    matching = [p for p in providers if p["name"] == name]
    if matching and (len(matching) != 1 or matching[0].get("type") != "OpenID"):
        raise ValueError("The finance identity provider name already belongs to another configuration.")
    provider = {"name": name, "type": "OpenID", "mappingMethod": "claim", "openID": {
        "clientID": str(UUID(client)), "clientSecret": {"name": secret_name},
        "issuer": f"https://login.microsoftonline.com/{UUID(tenant)}/v2.0", "extraScopes": ["profile", "email"],
        "claims": {"preferredUsername": ["preferred_username"], "name": ["name"], "email": ["email"], "groups": ["groups"]}}}
    if matching:
        providers[providers.index(matching[0])] = provider
    else:
        providers.append(provider)
    return {"apiVersion": existing["apiVersion"], "kind": "OAuth", "metadata": dict(existing["metadata"]),
            "spec": {**existing.get("spec", {}), "identityProviders": providers}}


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("current", type=Path)
    p.add_argument("--tenant", required=True)
    p.add_argument("--client", required=True)
    p.add_argument("--secret-name", required=True)
    a = p.parse_args()
    print(json.dumps(configure(json.loads(a.current.read_text(encoding="utf-8-sig")), a.tenant, a.client, a.secret_name), indent=2))
