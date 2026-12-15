"""Quantity-only comparisons for hybrid, industry and networking starters."""

import json
from decimal import Decimal
from pathlib import Path

import hcl2

ROOT = Path(__file__).resolve().parents[2]
DATA = "hybrid/arc-data-services"
FLUX = "hybrid/arc-enabled-kubernetes"
ARC = "hybrid/arc-kubernetes"
SQL = "hybrid/arc-sql-server"
LOCAL = "hybrid/azure-stack-hci"
AKS = LOCAL + "/aks-baseline"
NEXUS = "industry/azure-operator-nexus"
ORBITAL = "industry/azure-orbital"
MANAGER = "networking/azure-virtual-network-manager"
LINK = "networking/private-link-service"
WAN = "networking/virtual-wan/massive-scale/workload-spokes"


def _read(path, source):
    text = (ROOT / path / source).read_text(encoding="utf-8-sig")
    return json.loads(text) if source.endswith(".json") else hcl2.loads(text)


def _resource(doc, kind, name="main"):
    (block,) = [r[kind][name] for r in doc["resource"] if name in r.get(kind, {})]
    return block


def _inputs(doc, name):
    (run,) = [item[name] for item in doc["run"] if name in item]
    if run["command"] != "${plan}" or run.get("expect_failures"):
        raise ValueError(f"Review fixture for {name}")
    return run["variables"][0]


def _arm(doc, name):
    value = _resource(doc, "azurerm_resource_group_template_deployment", name)["template_content"]
    return json.loads(value.removeprefix("${jsonencode(").removesuffix(")}"))["resources"]


def _points(path, source, scenario, assumptions, exclusions, *metrics):
    for driver, quantity, unit in metrics:
        yield {
            "path": path,
            "source": f"{path}/{source}",
            "scenario": scenario,
            "driver": driver,
            "quantity": quantity,
            "unit": unit,
            "assumptions": assumptions,
            "exclusions": exclusions,
        }


def _arc():
    source = "tests/fixtures/control.json"
    spec = _read(DATA, source)["spec"]
    requests = spec["resources"]["controller"]["requests"]
    storage = spec["storage"]
    sizes = [requests["memory"], storage["data"]["size"], storage["logs"]["size"]]
    if (
        set(storage) != {"data", "logs"}
        or not requests["cpu"].endswith("m")
        or not all(size.endswith("Gi") for size in sizes)
    ):
        raise ValueError("Recheck Arc controller requests and storage profile.")
    cpu = int(requests["cpu"][:-1])
    memory, data, logs = (int(size[:-2]) for size in sizes)
    for sites in (1, 2):
        yield from _points(
            DATA,
            source,
            "1 controller profile" if sites == 1 else "2 controller profiles",
            "One test profile per independent site. One request and one data/log volume pair each.",
            "Actual pod and claim counts, replicas, SQL instances, editions and shared cluster headroom.",
            ("Controller CPU request", sites * cpu, "millicores"),
            ("Controller memory request", sites * memory, "GiB"),
            ("Controller volume requests", sites * (data + logs), "GiB"),
        )

    flux_source = "terraform/arc-enabled-kubernetes.tf"
    extension = _resource(
        _read(FLUX, flux_source), "azurerm_arc_kubernetes_cluster_extension", "flux"
    )
    if (
        extension["extension_type"] != "microsoft.flux"
        or extension["cluster_id"] != "${azurerm_arc_kubernetes_cluster.main.id}"
    ):
        raise ValueError("Recheck Flux extension target.")
    source = "terraform/adaptive-apps.tf"
    config = _resource(_read(FLUX, source), "azurerm_kubernetes_flux_configuration", "adaptive")
    (repo,) = config["git_repository"]
    if (
        repo["sync_interval_in_seconds"] != 60
        or config["count"] != "${var.adaptive_delivery == null ? 0 : 1}"
    ):
        raise ValueError("Recheck optional Flux source and cadence.")
    for hours in (8, 24):
        yield from _points(
            FLUX,
            source,
            f"{hours} active hours/day",
            "Optional adaptive delivery enabled. One Git source on a 60-second schedule for 30 days.",
            "Actual fetches, retries, kustomization runs, Flux resource requests and host licensing.",
            (
                "Scheduled Flux intervals",
                hours * 30 * 3600 // repo["sync_interval_in_seconds"],
                "intervals/30 days",
            ),
        )

    source = "terraform/arc_kubernetes.tf"
    doc = _read(ARC, source)
    main = _resource(_read(ARC, "terraform/monitoring.tf"), "azurerm_log_analytics_workspace")
    if (
        _arm(doc, "arc_cluster")
        or main["count"] != "${var.enable_monitoring ? 1 : 0}"
        or not _resource(doc, "azurerm_log_analytics_workspace", "this")
    ):
        raise ValueError("Recheck Arc cluster registration and workspace targets.")
    for path, file in [(FLUX, flux_source), (ARC, source)]:
        for nodes in (3, 6):
            metrics = [("Connected node capacity", 4 * nodes, "vCores")]
            assumptions = "Synthetic existing cluster with 4 vCores/node."
            if path == ARC:
                assumptions += " Empty ARM resource list. Assume external registration and distinct 100/10 MB per node daily to this/main."
                metrics.extend(
                    [
                        ("Workspace this stream", nodes * 3, "GB/30 days"),
                        ("Workspace main stream", Decimal(nodes * 300) / 1000, "GB/30 days"),
                    ]
                )
            else:
                assumptions += " One Flux extension on this cluster."
            yield from _points(
                path,
                file,
                f"{nodes} nodes",
                assumptions,
                "Actual onboarding, extension requests, ingestion pricing and shared host costs.",
                *metrics,
            )

    source = "terraform/tests/management.tftest.hcl"
    host = _inputs(_read(SQL, source), "observe_existing_extension")["arc_sql_host"]
    if host["machine_name"] != "SQLPILOT" or "extension" in host:
        raise ValueError("Recheck the existing SQL host observation fixture.")
    for cores in (4, 8):
        yield from _points(
            SQL,
            source,
            f"{cores} active cores",
            "One hypothetical instance on the observed SQLPILOT host, active for 730 hours before license checks.",
            "Edition, entitlements, shared cores, chargeable minima and Defender.",
            ("SQL inventory before entitlements", cores * 730, "core-hours/month"),
        )


def _local():
    for n in (3, 4):
        source = f"switchless/tests/profile-{n}.json"
        profile = _read(LOCAL, source)
        hosts = {h["name"] for h in profile["physicalNodes"]}
        if (
            len(profile["physicalNodes"]) != n
            or len(profile["arcNodeResourceIds"]) != n
            or len(hosts) != n
            or hosts != {a.rsplit("/", 1)[1] for a in profile["arcNodeResourceIds"]}
        ):
            raise ValueError("Recheck physical Azure Local nodes against Arc IDs.")
        yield from _points(
            LOCAL,
            source,
            f"{n} hosts",
            "Switchless fixture. Assume 16 physical cores per listed host.",
            "Processor inventory, benefit coverage, hardware and licensing.",
            ("Physical CPU inventory", len(hosts) * 16, "physical cores"),
        )

    source = "terraform/main.tf"
    doc = _read(AKS, source)
    guests = _resource(doc, "azapi_resource", "provisioned")["body"]["properties"]
    (workers,) = guests["agentPoolProfiles"]
    control = guests["controlPlane"]
    defaults = {k: v.get("default") for b in doc["variable"] for k, v in b.items()}
    if (
        (control["count"], workers["count"]) != ("${var.control_planes}", "${var.worker_count}")
        or control["vmSize"] != "Standard_A4_v2"
        or workers["vmSize"] != control["vmSize"]
        or workers["osType"] != "Linux"
    ):
        raise ValueError("Recheck Azure Local guest sizes and counts.")
    test = _read(AKS, "terraform/tests/baseline.tftest.hcl")
    for planes in (
        defaults["control_planes"],
        _inputs(test, "five_control_planes")["control_planes"],
    ):
        yield from _points(
            AKS,
            source,
            f"{planes} control plane guests",
            f"Add {defaults['worker_count']} Linux workers at the same local guest size.",
            "Host CPU, RAM, disks, maintenance reserve, extensions and available site capacity.",
            ("Azure Local guests", planes + defaults["worker_count"], "Standard_A4_v2 guests"),
        )


def _industry():
    source = "terraform/azure-operator-nexus.tf"
    (cluster,) = _arm(_read(NEXUS, source), "nexus_cluster")
    properties = cluster["properties"]
    if (
        properties["clusterType"] != "SingleRack"
        or properties["aggregatorOrSingleRackDefinition"]["bareMetalMachineConfigurationData"]
    ):
        raise ValueError("Recheck the Nexus rack type and server inventory.")
    for sites in (1, 2):
        yield from _points(
            NEXUS,
            source,
            "1 site" if sites == 1 else "2 independent sites",
            "One SingleRack placeholder per site for an operator quote. Server list empty.",
            "Validated SKU, servers per rack, network, installation and recurring support.",
            ("Racks to quote", sites, "racks"),
        )

    source = "terraform/orbital.tf"
    (link,) = _resource(_read(ORBITAL, source), "azurerm_orbital_spacecraft")["links"]
    if (link["direction"], link["center_frequency_mhz"], link["bandwidth_mhz"]) != (
        "Downlink",
        2250,
        1,
    ):
        raise ValueError("Recheck the spacecraft downlink.")
    for contacts in (30, 120):
        minutes = contacts * 8
        yield from _points(
            ORBITAL,
            source,
            f"{contacts} contacts/month",
            "One hypothetical S-band station. 8 min/contact at 1 Mbit/s assumed payload, independent of link bandwidth.",
            "Visibility, current orbit, eligibility, booking overhead, losses and downstream storage.",
            ("Reserved downlink", minutes, "minutes/month"),
            ("Received payload", Decimal(minutes * 60) / 8000, "GB/month"),
        )


def _network():
    source = "terraform/azure-virtual-network-manager.tf"
    manager = _resource(_read(MANAGER, source), "azurerm_network_manager")
    if manager["scope"] != [
        {
            "subscription_ids": [
                "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
            ]
        }
    ] or set(manager["scope_accesses"]) != {"Connectivity", "SecurityAdmin"}:
        raise ValueError("Recheck Network Manager feature and subscription scope.")
    for n in (1, 10):
        yield from _points(
            MANAGER,
            source,
            "1 VNet in scope" if n == 1 else "10 VNets in scope",
            "One subscription. Assume both allowed features applied to the same VNets for 730 hours. Count each VNet once.",
            "Actual group membership, active configurations, billing mode and shared scopes.",
            ("Managed network coverage", n * 730, "VNet-hours/month"),
        )

    source = "terraform/pls.tf"
    doc = _read(LINK, source)
    service = _resource(doc, "azurerm_private_link_service")
    if (
        _resource(doc, "azurerm_lb")["sku"] != "Standard"
        or service["load_balancer_frontend_ip_configuration_ids"]
        != ["${azurerm_lb.main.frontend_ip_configuration[0].id}"]
        or any(
            set(b) & {"azurerm_lb_rule", "azurerm_lb_outbound_rule", "azurerm_private_endpoint"}
            for b in doc["resource"]
        )
    ):
        raise ValueError("Recheck the Standard provider frontend and undeclared connections.")
    for rules, endpoints in [(1, 1), (5, 10)]:
        yield from _points(
            LINK,
            source,
            f"Rules {rules}, endpoints {endpoints}",
            "Hypothetical additions to the provider frontend. Each rule and approved consumer connection active 730 hours.",
            "Rule bundles, endpoint ownership, processed traffic, data transfer and actual approvals.",
            ("Provider load balancing", rules * 730, "rule-hours/month"),
            ("Consumer connectivity", endpoints * 730, "endpoint-hours/month"),
        )

    source = "terraform/main.tf"
    doc = _read(WAN, source)
    test = _read(WAN, "terraform/tests/spokes.tftest.hcl")
    (layout,) = doc["locals"]
    if (
        "range(4)" not in layout["hubs"]
        or "floor(i / 2)" not in layout["hubs"]
        or "range(var.spokes_per_hub)" not in layout["spokes"]
        or _resource(doc, "azurerm_virtual_network", "workload")["for_each"] != "${local.spokes}"
        or test["variables"][0]["regions"] != ["eastus2", "westus2"]
    ):
        raise ValueError("Recheck hub distribution and workload spoke fan-out.")
    (default,) = [v["spokes_per_hub"]["default"] for v in doc["variable"] if "spokes_per_hub" in v]
    for count in (default, _inputs(test, "expanded_landing_zones")["spokes_per_hub"]):
        yield from _points(
            WAN,
            source,
            f"{count} spokes per hub",
            "Fixture regions. Each East US 2 spoke sends 100 GB/month to one West US 2 peer. Two source hubs, count each flow once.",
            "Attachments, reverse flows, inspection, routing and repeated processing along the path.",
            ("One-way spoke traffic", count * 2 * 100, "GB/month"),
        )


def scenarios():
    return [*_arc(), *_local(), *_industry(), *_network()]
