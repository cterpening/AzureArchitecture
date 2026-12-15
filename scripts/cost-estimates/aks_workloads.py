"""Show configured AKS pod requests separately from optional extra node compute."""

import argparse
import csv
import json
from datetime import date
from decimal import Decimal

import inventory
import yaml
from rate_watch import normalize

AGENT = "ai-ml/azure-ai-foundry-agent-baseline/agent-pool"
BASE = "compute/aks-baseline"
GITOPS = BASE + "/examples/gitops"
TERMINAL = "database/sql-database-security-module/zos-oltp"
RELEASE = "devops/cicd-pipeline-azure-devops/examples/aks-release"
STAGES = ("staging", "production")
SNAPSHOT = date(2026, 12, 13)


def _text(path):
    return (inventory.ROOT / path).read_text(encoding="utf-8-sig")


def _require(condition, source):
    if not condition:
        raise ValueError(f"Review changed AKS inputs in {source}.")


def _integer(value, low, high, name):
    if type(value) is not int or not low <= value <= high:
        raise ValueError(f"Give {name} as an integer from {low} to {high}.")


def _pod(doc, source, cpu, memory):
    spec = doc["spec"]["template"]["spec"]
    containers = spec["containers"]
    _require(
        len(containers) == 1
        and not {"initContainers", "overhead", "resources"} & spec.keys()
        and containers[0]["resources"]["requests"] == {"cpu": f"{cpu}m", "memory": f"{memory}Mi"},
        source,
    )
    return cpu, memory


def _deployment(doc, source, replicas, cpu, memory):
    _require(doc["kind"] == "Deployment", source)
    _require(type(doc["spec"]["replicas"]) is int and doc["spec"]["replicas"] == replicas, source)
    return replicas, *_pod(doc, source, cpu, memory)


def _standalone(case):
    source = case + "/workload.yaml"
    docs = list(yaml.safe_load_all(_text(source)))
    kinds = ["Namespace", "ServiceAccount", "Deployment", "Service"]
    if case == AGENT:
        kinds.append("HorizontalPodAutoscaler")
    _require([doc["kind"] for doc in docs] == kinds, source)
    deployment = docs[2]
    namespace = "zos-pilot" if case == TERMINAL else "agent-pool"
    _require(deployment["metadata"]["namespace"] == namespace, source)
    if case == TERMINAL:
        return _deployment(deployment, source, 2, 100, 128)
    hpa = docs[-1]["spec"]
    _require(
        docs[-1]["metadata"]["namespace"] == deployment["metadata"]["namespace"]
        and hpa["scaleTargetRef"]
        == {"kind": "Deployment", "name": deployment["metadata"]["name"], "apiVersion": "apps/v1"},
        source,
    )
    _require((hpa["minReplicas"], hpa["maxReplicas"]) == (2, 10), source)
    return _deployment(deployment, source, hpa["minReplicas"], 250, 256), hpa["maxReplicas"]


def _gitops():
    config = GITOPS + "/config"
    terraform = inventory.parse(GITOPS + "/terraform")["main.tf"]
    variables = {k: v for b in terraform["variable"] for k, v in b.items()}
    (flux,) = (
        r["azurerm_kubernetes_flux_configuration"]["delivery"]
        for r in terraform["resource"]
        if "azurerm_kubernetes_flux_configuration" in r
    )
    (overlay,) = flux["kustomizations"]
    _require(
        variables["configuration_path"]["default"] == "./" + config
        and flux["for_each"] == "${toset([staging, production])}"
        and flux["namespace"] == "delivery-${each.key}"
        and flux["continuous_reconciliation_enabled"] is True
        and overlay["path"] == '${trimsuffix(var.configuration_path, "/")}/${each.key}',
        GITOPS + "/terraform/main.tf",
    )
    for name in ("base", *STAGES):
        source = f"{config}/{name}/kustomization.yaml"
        k = yaml.safe_load(_text(source))
        expected = ["deployment.yaml", "service.yaml"] if name == "base" else ["../base"]
        _require(
            k["kind"] == "Kustomization"
            and k["resources"] == expected
            and set(k) <= {"apiVersion", "kind", "namespace", "resources", "configMapGenerator"}
            and (name == "base" or k["namespace"] == f"delivery-{name}"),
            source,
        )
    source = config + "/base/service.yaml"
    _require(yaml.safe_load(_text(source))["kind"] == "Service", source)
    source = config + "/base/deployment.yaml"
    return _deployment(yaml.safe_load(_text(source)), source, 1, 10, 16)


def _release():
    source = RELEASE + "/azure-pipelines.yml"
    pipeline = yaml.safe_load(_text(source))
    (engine,) = (v for v in pipeline["parameters"] if v["name"] == "deploymentEngine")
    build, *stages = pipeline["stages"]
    _require(
        build["stage"] == "Build"
        and len(stages) == len(STAGES)
        and engine["default"] == "manifests"
        and engine["values"] == ["manifests", "helm"],
        source,
    )
    for name, stage in zip(STAGES, stages):
        params = stage["parameters"]
        _require(
            stage["template"] == "deploy-stage.yml"
            and params["stage"] == name.title()
            and params["namespace"] == f"$({name}Namespace)"
            and params["deploymentEngine"] == "${{ parameters.deploymentEngine }}",
            source,
        )

    source = RELEASE + "/deploy.json"
    manifests = _deployment(json.loads(_text(source)), source, 1, 10, 16)
    source = RELEASE + "/chart/templates/app.yaml"
    # Only the release name, digest and revision vary in this chart. Never run Helm.
    _require(list((inventory.ROOT / source).parent.iterdir()) == [inventory.ROOT / source], source)
    first, second, body = _text(source).split("\n", 2)
    _require(
        all(
            line.startswith("{{- if not (regexMatch ") and line.endswith("{{ end }}")
            for line in (first, second)
        ),
        source,
    )
    for token in (".Release.Name", ".Values.image | quote", ".Values.revision | quote"):
        body = body.replace("{{ " + token + " }}", "sample")
    _require("{{" not in body, source)
    deployment, service, hook = yaml.safe_load_all(body)
    _require(
        service["kind"] == "Service"
        and hook["kind"] == "Job"
        and hook["metadata"]["annotations"]["helm.sh/hook"] == "post-install,post-upgrade"
        and hook["spec"].get("parallelism", 1) == hook["spec"].get("completions", 1) == 1
        and hook["spec"]["backoffLimit"] == 0,
        source,
    )
    _pod(hook, source, 10, 16)
    return manifests, _deployment(deployment, source, 2, 10, 16)


def _number(value):
    return format(value.normalize(), "f")


def scenarios(*, hours=730, agent_replicas=None, stage=None):
    """Return separate steady-state cases. Monetary attribution requires cluster evidence."""
    _integer(hours, 1, 730, "hours")
    if stage is not None and stage not in STAGES:
        raise ValueError("Choose staging or production.")
    stages = STAGES if stage is None else (stage,)
    (minimum, cpu, memory), maximum = _standalone(AGENT)
    agents = (("hpa-min", minimum), ("hpa-max", maximum))
    if agent_replicas is not None:
        _integer(agent_replicas, minimum, maximum, "agent replicas")
        agents = (("hpa-selected", agent_replicas),)
    manifests, helm = _release()
    rows = []

    def add(case, variant, pod, targets):
        count, millicores, mib = pod
        replicas = count * len(targets)
        replica_hours = Decimal(replicas * hours)
        rows.append(
            {
                "path": case,
                "variant": variant,
                "targets": list(targets),
                "replicas": replicas,
                "hours": hours,
                "millicoresPerPod": millicores,
                "miBPerPod": mib,
                "vcpuHours": _number(replica_hours * millicores / 1000),
                "gibHours": _number(replica_hours * mib / 1024),
                "monthlyUSD": None,
            }
        )

    for variant, count in agents:
        add(AGENT, variant, (count, cpu, memory), ("agent-pool",))
    add(GITOPS, stage or "both-overlays", _gitops(), stages)
    add(TERMINAL, "terminal", _standalone(TERMINAL), ("zos-pilot",))
    add(RELEASE, "manifests", manifests, stages)
    add(RELEASE, "helm", helm, stages)
    return rows


def extra_node(hours=730):
    """Price one additional Linux VM if the GitOps parent user pool actually grows."""
    _integer(hours, 1, 730, "extra node hours")
    folder = BASE + "/terraform"
    rows, *_ = inventory.extract(BASE, folder, inventory.parse(folder))
    address = "azurerm_kubernetes_cluster_node_pool.user"
    (pool,) = (r for r in rows if r["address"] == address)
    attrs = pool["attrs"]
    source = BASE + "/examples/cost-estimate/inventory.csv"
    with (inventory.ROOT / source).open(encoding="utf-8-sig", newline="") as stream:
        (vm,) = (
            row
            for row in csv.DictReader(stream, strict=True)
            if row["ResourceId"] == f"{BASE}/{address}"
        )
    _require(
        attrs["auto_scaling_enabled"] is True
        and attrs["min_count"] == 3
        and attrs["max_count"] == 10
        and vm["InstanceCount"] == "3"
        and vm["HoursPerMonth"] == "730"
        and vm["ServiceId"] == "Compute_VM"
        and vm["Currency"] == "USD"
        and vm["Region"] == pool["region"] == "eastus2"
        and vm["SkuOrTier"] == attrs["vm_size"] == "Standard_D4s_v3"
        and vm["OperatingSystem"] == attrs.get("os_type", "Linux") == "Linux"
        and attrs.get("priority", "Regular") == "Regular",
        source,
    )
    source = "catalog/cost-rates.csv"
    with (inventory.ROOT / source).open(encoding="utf-8-sig", newline="") as stream:
        (rate,) = (
            normalize(r)
            for r in csv.DictReader(stream, strict=True)
            if r["armRegionName"] == vm["Region"]
            and r["armSkuName"] == vm["SkuOrTier"]
            and r["productName"] == "Virtual Machines DSv3 Series"
        )
    _require(
        rate["serviceName"] == "Virtual Machines"
        and rate["meterName"] == "D4s v3"
        and rate["tierMinimumUnits"] == 0
        and rate["unitPrice"] > 0
        and rate["unitOfMeasure"] == "1 Hour"
        and rate["effectiveStartDate"].date() <= SNAPSHOT
        and (not rate["effectiveEndDate"] or SNAPSHOT < rate["effectiveEndDate"].date()),
        source,
    )
    return {
        "scope": "One additional GitOps parent user node, Linux VM compute only",
        "resource": vm["ResourceId"],
        "region": vm["Region"],
        "sku": vm["SkuOrTier"],
        "hours": hours,
        "meterId": rate["meterId"],
        "snapshot": SNAPSHOT.isoformat(),
        "hourlyUSD": _number(rate["unitPrice"]),
        "monthlyUSD": _number(rate["unitPrice"] * hours),
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--hours", type=int, default=730, help="Sustained pod hours, 1 to 730")
    parser.add_argument("--stage", choices=STAGES, help="Limit both delivery examples to one stage")
    parser.add_argument("--agent-replicas", type=int, help="Select one HPA count, 2 to 10")
    parser.add_argument("--extra-node-hours", type=int, help="Separate GitOps VM example, 1 to 730")
    args = parser.parse_args(argv)
    try:
        report = {
            "scope": "Alternative pod requests only. Excludes transient jobs and shared services.",
            "scenarios": scenarios(
                hours=args.hours, agent_replicas=args.agent_replicas, stage=args.stage
            ),
        }
        if args.extra_node_hours is not None:
            report["conditionalCompute"] = extra_node(args.extra_node_hours)
    except (KeyError, TypeError, ValueError, yaml.YAMLError) as exc:
        parser.error(str(exc))
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
