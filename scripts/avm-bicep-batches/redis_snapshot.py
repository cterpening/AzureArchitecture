"""Supply the deployed cluster SKU when Bicep evaluates Redis child settings offline."""

import json


def object_value(mapping, key):
    value = mapping.get(key)
    return value if isinstance(value, dict) else {}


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
        params = object_value(props, "parameters")
        sku = object_value(params, "skuName").get("value")
        if not isinstance(sku, str) or sku.startswith("[") or "database" not in params:
            continue
        deployments = object_value(props, "template").get("resources", {})
        if not isinstance(deployments, (dict, list)):
            continue
        parents = deployments.values() if isinstance(deployments, dict) else deployments
        if not any(parent["type"] == "Microsoft.Cache/redisEnterprise" and
                   object_value(parent, "sku").get("name") == "[parameters('skuName')]" for parent in parents):
            continue
        for deployment in parents:
            if deployment["type"].casefold() != "microsoft.resources/deployments":
                continue
            child_template = object_value(object_value(deployment, "properties"), "template")
            children = object_value(child_template, "resources")
            cluster = children.get("redisCluster", {}) if isinstance(children, dict) else {}
            if cluster.get("type") != "Microsoft.Cache/redisEnterprise" or not cluster.get("existing"):
                continue
            operand = f"reference('redisCluster', '{cluster['apiVersion']}', 'full').sku.name"
            for child in children.values():
                if child["type"] != "Microsoft.Cache/redisEnterprise/databases":
                    continue
                access = object_value(child, "properties").get("accessKeysAuthentication")
                if isinstance(access, str) and operand in access:
                    # The deployed parent uses this literal SKU. Keep the complete SKU-family
                    # predicate and the nested accessKeysAuthentication input for evaluation.
                    child["properties"]["accessKeysAuthentication"] = access.replace(operand, "'" + sku + "'")
                    changed = True
    if changed:
        path = path.with_name("resolved-redis-" + path.name)
        path.write_text(json.dumps(template), encoding="utf-8")
    return path
