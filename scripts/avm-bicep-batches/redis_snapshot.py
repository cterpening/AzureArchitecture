"""Supply the deployed cluster SKU when Bicep evaluates Redis child settings offline."""

import json


def resolve_cluster_sku(path):
    template = json.loads(path.read_text(encoding="utf-8-sig"))
    changed = False
    resources = template["resources"]
    for resource in resources.values() if isinstance(resources, dict) else resources:
        if resource["type"].casefold() != "microsoft.resources/deployments":
            continue
        props = resource.get("properties", {})
        if not isinstance(props, dict):
            continue
        params = props.get("parameters", {})
        sku = params.get("skuName", {}).get("value") if isinstance(params.get("skuName"), dict) else None
        if not isinstance(sku, str) or sku.startswith("[") or "database" not in params:
            continue
        deployments = props.get("template", {}).get("resources", {})
        parents = deployments.values() if isinstance(deployments, dict) else deployments
        if not any(parent["type"] == "Microsoft.Cache/redisEnterprise" and
                   parent.get("sku", {}).get("name") == "[parameters('skuName')]" for parent in parents):
            continue
        for deployment in deployments.values() if isinstance(deployments, dict) else deployments:
            children = deployment.get("properties", {}).get("template", {}).get("resources", {})
            cluster = children.get("redisCluster", {}) if isinstance(children, dict) else {}
            if cluster.get("type") != "Microsoft.Cache/redisEnterprise" or not cluster.get("existing"):
                continue
            operand = f"reference('redisCluster', '{cluster['apiVersion']}', 'full').sku.name"
            for child in children.values():
                if child["type"] != "Microsoft.Cache/redisEnterprise/databases":
                    continue
                access = child["properties"].get("accessKeysAuthentication", "")
                if operand in access:
                    # The deployed parent uses this literal SKU. Keep the complete SKU-family
                    # predicate and the nested accessKeysAuthentication input for evaluation.
                    child["properties"]["accessKeysAuthentication"] = access.replace(operand, "'" + sku + "'")
                    changed = True
    if changed:
        path = path.with_name("resolved-redis-" + path.name)
        path.write_text(json.dumps(template), encoding="utf-8")
    return path
