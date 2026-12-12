"""Check ARM exports of the workload account and platform-vended spoke before deployment."""
import argparse
import ipaddress
import json
from pathlib import Path


def validate(settings, account, integration, endpoints, agent, route_table):
    def require(value, message):
        if not value:
            raise ValueError(message)

    def resource_id(resource):
        return resource["id"].lower()

    def delegations(subnet):
        return {d["properties"]["serviceName"].lower() for d in subnet["properties"].get("delegations", [])}

    group = settings["resource_group"].lower()
    account_id = resource_id(account)
    require(account_id.endswith(f"/resourcegroups/{group}/providers/microsoft.cognitiveservices/accounts/{settings['account'].lower()}"),
            "The exported account does not match the workload settings.")
    props = account["properties"]
    require(account["kind"] == "AIServices" and props.get("publicNetworkAccess") == "Disabled" and
            props.get("disableLocalAuth") is True, "The Foundry account must use private network access and Entra authentication.")
    app_id, pe_id, agent_id = (resource_id(s) for s in (integration, endpoints, agent))
    require((app_id, pe_id) == (settings["integration_subnet_id"].lower(), settings["endpoint_subnet_id"].lower()),
            "The exported App Service or endpoint subnet differs from the workload inputs.")
    require(len({app_id, pe_id, agent_id}) == 3 and
            len({v.rsplit("/subnets/", 1)[0] for v in (app_id, pe_id, agent_id)}) == 1, "Use three separate subnets in the workload spoke.")
    require("microsoft.web/serverfarms" in delegations(integration), "Delegate the integration subnet to App Service.")
    require(not delegations(endpoints), "The dedicated private endpoint subnet must be undelegated.")
    require("microsoft.app/environments" in delegations(agent), "Delegate the Foundry injection subnet to Microsoft.App/environments.")
    agent_props = agent["properties"]
    prefixes = agent_props.get("addressPrefixes") or [agent_props.get("addressPrefix")]
    require(any(cidr and (net := ipaddress.ip_network(cidr)).version == 4 and net.prefixlen <= 27 for cidr in prefixes),
            "Foundry requires an injected IPv4 subnet of /27 or larger.")
    injections = [v for v in props.get("networkInjections", []) if v.get("subnetArmId", "").lower() == agent_id
                  and not v.get("useMicrosoftManagedNetwork", False)]
    require(injections, "The existing Foundry account must be injected into the declared spoke subnet.")
    require(resource_id(integration["properties"].get("routeTable", {"id": ""})) == resource_id(route_table),
            "Export the route table associated with the web integration subnet.")
    routes = [r["properties"] for r in route_table["properties"].get("routes", [])]
    require(any(r.get("addressPrefix") == "0.0.0.0/0" and r.get("nextHopType") == "VirtualAppliance"
                and ipaddress.ip_address(r["nextHopIpAddress"]).version == 4 for r in routes),
            "The web integration subnet needs the platform firewall's IPv4 default route.")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("settings", type=Path, help="Terraform-format settings JSON for either implementation")
    parser.add_argument("exports", type=Path, help="Directory with account, integration, endpoints, agent and route-table ARM JSON files")
    args = parser.parse_args()
    def read(path):
        return json.loads(path.read_text(encoding="utf-8-sig"))
    validate(read(args.settings)["settings"], *(read(args.exports / f"{name}.json") for name in
                                               ("account", "integration", "endpoints", "agent", "route-table")))
    print("Verified the private account, three spoke subnets, agent injection and the web firewall route.")


if __name__ == "__main__":
    main()
