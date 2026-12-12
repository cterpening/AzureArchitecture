"""Deploy or preview one SAP landscape with independently recoverable site and fabric states."""
import argparse
import ipaddress
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from uuid import UUID

HERE = Path(__file__).resolve().parent
# Keep address slots stable when editing the order of deployment.
SITES = [
    ("sandbox", "SBX", "dev", 0), ("development", "DEV", "dev", 1),
    ("quality", "QAS", "staging", 2), ("preproduction", "PRE", "staging", 3),
    ("production", "PRD", "prod", 4), ("recovery", "PRD", "prod", 5),
]
VNET = re.compile(r"/subscriptions/([\da-f-]{36})/resourceGroups/([^/]+)/providers/Microsoft\.Network/virtualNetworks/([^/]+)", re.I)


def subscription(value):
    return str(UUID(value))


def vnet_parts(value):
    match = VNET.fullmatch(value)
    if not match:
        raise ValueError(f"Invalid virtual network resource ID: {value}")
    return subscription(match[1]), match[2], match[3]


def make_sites(config, public_key):
    if len(public_key.splitlines()) != 1 or not re.fullmatch(r"(?:ssh-rsa|ssh-ed25519) [A-Za-z0-9+/]+=*(?: [^\r\n]+)?", public_key):
        raise ValueError("Use a one-line OpenSSH RSA or Ed25519 public key.")
    net = ipaddress.IPv4Network(config["landscape_cidr"])
    if net.prefixlen != 16 or not re.fullmatch("[a-z][a-z0-9]{0,3}", config["prefix"]):
        raise ValueError("Supply an aligned IPv4 /16 and a one- to four-character lowercase prefix.")
    nonprod = subscription(config["nonproduction_subscription"])
    prod = subscription(config["production_subscription"])
    hubs = config["hubs"]
    hub_subs = {vnet_parts(hubs[role]["id"])[0] for role in ("primary", "recovery")}
    if len(hub_subs) != 1 or len({*hub_subs, prod, nonprod}) != 3:
        raise ValueError("Use three separate subscriptions for connectivity, nonproduction and production.")
    if hubs["primary"]["id"].lower() == hubs["recovery"]["id"].lower():
        raise ValueError("The recovery region needs its own hub and ExpressRoute gateway.")
    if config["primary_region"].lower() == config["recovery_region"].lower():
        raise ValueError("Primary and recovery regions must differ.")
    networks = [net, *[ipaddress.IPv4Network(h["cidr"]) for h in hubs.values()],
                *[ipaddress.IPv4Network(prefix) for prefix in config["on_premises"]]]
    if any(a.overlaps(b) for i, a in enumerate(networks) for b in networks[i + 1:]):
        raise ValueError("Landscape, hubs and on-premises networks must have nonoverlapping addresses.")
    if not re.fullmatch(r"Standard_[A-Za-z0-9_]+", config["production_hana_vm_size"]):
        raise ValueError("Supply a production VM SKU sized and SAP-certified for this workload.")
    sites = {}
    spaces = list(net.subnets(new_prefix=20))
    for tier, sid, env, index in SITES:
        primary = tier != "recovery"
        partner = {"production": 5, "recovery": 4}.get(tier)
        prefixes = list(spaces[index].subnets(new_prefix=24))
        role = "primary" if primary else "recovery"
        project = config["prefix"] + ("pdr" if tier == "recovery" else sid.lower())
        params = dict(project_name=project, environment=env, sap_sid=sid,
                      admin_ssh_public_key=public_key, location=config[role + "_region"],
                      vnet_address_space=str(spaces[index]), subnet_app_prefix=str(prefixes[0]),
                      subnet_db_prefix=str(prefixes[1]), subnet_mgmt_prefix=str(prefixes[2]),
                      subnet_anf_prefix=str(prefixes[3]), subnet_bastion_prefix=str(next(prefixes[4].subnets(new_prefix=27))),
                      enable_ha=tier in ("preproduction", "production", "recovery"), enable_anf=False,
                      app_server_count=1 if tier in ("sandbox", "development", "quality") else 2,
                      landscape_networking=True, site_code="dr" if tier == "recovery" else "pr",
                      tags={**config["tags"], "SAPSystem": sid, "SAPTier": tier})
        if partner is not None:
            params["hana_vm_size"] = config["production_hana_vm_size"]
            params["replication_peer_prefix"] = str(list(spaces[partner].subnets(new_prefix=24))[1])
        if tier == "production" and config.get("internet_edge"):
            params["internet_edge"] = config["internet_edge"]
        sites[tier] = {"params": params, "hub": hubs[role]["id"], "subscription": prod if partner is not None else nonprod}
    return sites


def fabric_params(sites, tier, outputs):
    configured = sites[tier]
    site = configured["params"]
    for role in sites:
        sub, _, _ = vnet_parts(outputs[role]["vnet"])
        if sub != sites[role]["subscription"]:
            raise ValueError(f"Base output for {role} is outside its workload subscription.")
    partner = {"production": "recovery", "recovery": "production"}.get(tier)
    result = dict(sid=site["sap_sid"], tier=tier, location=site["location"], vnet_id=outputs[tier]["vnet"],
                  hub_id=configured["hub"], app_cidr=site["subnet_app_prefix"], workspace_id=outputs[tier]["workspace"])
    if partner:
        result["peer_id"] = outputs[partner]["vnet"]
    if tier == "recovery":
        src = sites["production"]["params"]
        sid = src["sap_sid"].lower()
        sub, rg, _ = vnet_parts(outputs["production"]["vnet"])
        result["replication_source"] = {
            "location": src["location"],
            "id": f"/subscriptions/{sub}/resourceGroups/{rg}/providers/Microsoft.NetApp/netAppAccounts/anf-{sid}-production/capacityPools/premium/volumes/sapmnt-{sid}",
        }
    return {"site": result, "tags": site["tags"]}


def save(path, value):
    tmp = path.with_suffix(path.suffix + ".tmp")
    tmp.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
    tmp.replace(path)


def camel(name):
    first, *rest = name.split("_")
    return first + "".join(word.title() for word in rest)


def stage(engine, phase, directory, params):
    directory.mkdir(parents=True, exist_ok=True)
    source = HERE.parent if phase == "sites" else HERE
    if engine == "terraform":
        # State, backend settings, provider locks, and old receipts are preserved on reruns.
        for file in (source / "terraform").glob("*.tf"):
            shutil.copyfile(file, directory / file.name)
        save(directory / "landscape.auto.tfvars.json", params)
    else:
        parameters = {(camel(k) if phase == "sites" else k): {"value": v} for k, v in params.items()}
        save(directory / "parameters.json", {"$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
                                              "contentVersion": "1.0.0.0", "parameters": parameters})
    return source / "bicep" / "main.bicep"


def invoke(engine, phase, action, directory, deployment, template, site):
    env = {**os.environ, "ARM_SUBSCRIPTION_ID": site["subscription"]}
    def call(args, capture=False):
        args[0] = shutil.which(args[0]) or args[0]
        return subprocess.run(args, cwd=directory, env=env, check=True, stdout=subprocess.PIPE if capture else None,
                              encoding="utf-8").stdout

    if engine == "terraform":
        call(["terraform", "init", "-input=false"])
        if action == "plan":
            call(["terraform", "plan", "-input=false"])
            return
        call(["terraform", "apply", "-input=false", "-auto-approve"])
        if phase == "sites":
            data = json.loads(call(["terraform", "output", "-json"], capture=True))
            return {"vnet": data["vnet_id"]["value"], "workspace": data["log_analytics_workspace_id"]["value"]}
    else:
        cmd = ["az", "deployment", "sub", "what-if" if action == "plan" else "create",
               "--subscription", site["subscription"], "--location", site["params"]["location"],
               "--name", deployment, "--template-file", str(template), "--parameters", "@parameters.json"]
        if action == "plan":
            call(cmd)
        else:
            data = json.loads(call(cmd + ["--query", "properties.outputs", "-o", "json"], capture=True))
            if phase == "sites":
                return {"vnet": data["vnetId"]["value"], "workspace": data["logAnalyticsWorkspaceId"]["value"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("prepare", "plan", "apply"))
    parser.add_argument("phase", choices=("sites", "fabric"))
    parser.add_argument("--engine", choices=("terraform", "bicep"), required=True)
    parser.add_argument("--config", type=Path, required=True)
    parser.add_argument("--ssh-key", type=Path, required=True)
    parser.add_argument("--directory", type=Path, required=True)
    args = parser.parse_args()
    config = json.loads(args.config.read_text(encoding="utf-8"))
    sites = make_sites(config, args.ssh_key.read_text(encoding="utf-8").strip())
    work = args.directory.resolve()
    work.mkdir(parents=True, exist_ok=True)
    marker = work / "deployment-identity.json"
    identity = {"engine": args.engine, "sites": {t: [s["subscription"], s["params"]["location"], s["params"]["project_name"]]
                                                  for t, s in sites.items()}}
    if marker.exists() and json.loads(marker.read_text(encoding="utf-8")) != identity:
        parser.error("Use a separate workspace when changing deployment engines, site locations, subscriptions or names.")
    save(marker, identity)
    outputs_path = work / "site-outputs.json"
    outputs = json.loads(outputs_path.read_text(encoding="utf-8")) if outputs_path.exists() else {}
    if args.phase == "fabric" and set(outputs) != set(sites):
        parser.error("Deploy all six sites first to obtain their real VNet and monitoring IDs.")
    for tier, site in sites.items():
        directory = work / tier / args.phase
        params = site["params"] if args.phase == "sites" else fabric_params(sites, tier, outputs)
        template = stage(args.engine, args.phase, directory, params)
        if args.action != "prepare":
            name = site["params"]["project_name"] + "-" + args.phase
            result = invoke(args.engine, args.phase, args.action, directory, name, template, site)
            if result is not None:
                outputs[tier] = result
                save(outputs_path, outputs)
        print(f"{args.action} {tier} {args.phase}")


if __name__ == "__main__":
    main()
