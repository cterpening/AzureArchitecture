"""Extract the three starters' category input from saved Azure Monitor JSON exports."""
import argparse
import json
from pathlib import Path
import sys


RESOURCE_TYPES = {
    "microsoft.redhatopenshift/openshiftclusters",
    "microsoft.devtestlab/labs",
    "microsoft.labservices/labs",
}


def target(record, kind):
    resource_id = record.get("id")
    suffix = "/providers/microsoft.insights/" + kind + "/"
    if not isinstance(resource_id, str) or suffix not in resource_id.lower():
        raise ValueError("Expected a full Azure Monitor resource ID on each record.")
    parent, child = resource_id.lower().rsplit(suffix, 1)
    if not child or "/" in child:
        raise ValueError("Invalid Azure Monitor child resource ID.")
    return parent


def properties(record):
    values = record.get("properties", record)
    if not isinstance(values, dict):
        raise ValueError("Expected Azure Monitor resource properties.")
    return values


def rows(value, context):
    if not isinstance(value, list) or any(not isinstance(r, dict) for r in value):
        raise ValueError(f"Expected an array of {context}.")
    return value


def category_inputs(categories, setting):
    if not isinstance(setting, dict):
        raise ValueError("Supply one setting from diagnostic-settings show.")
    parent = target(setting, "diagnosticsettings")
    resource = parent.split("/providers/")[-1].split("/")
    if len(resource) != 3 or "/".join(resource[:2]) not in RESOURCE_TYPES:
        raise ValueError("Expected a classic ARO cluster, DevTest Lab or Lab Services resource.")
    if isinstance(categories, dict) and categories.get("nextLink"):
        raise ValueError("Supply all category pages before converting the setting.")
    catalog = categories.get("value") if isinstance(categories, dict) else categories
    supported = {key: set() for key in ("log_categories", "log_groups", "metrics")}
    for record in rows(catalog, "supported categories"):
        if target(record, "diagnosticsettingscategories") != parent:
            raise ValueError("The category and setting exports identify different resources.")
        props, name = properties(record), record.get("name")
        if not isinstance(name, str) or not name:
            raise ValueError("A supported category is missing its name.")
        category_type = props.get("categoryType")
        if category_type == "Metrics":
            supported["metrics"].add(name)
        elif category_type == "Logs":
            supported["log_categories"].add(name)
            groups = props.get("categoryGroups") or []
            if not isinstance(groups, list) or any(not isinstance(g, str) or not g for g in groups):
                raise ValueError("Invalid categoryGroups on a supported log.")
            supported["log_groups"].update(groups)
        else:
            raise ValueError(f"Unknown category type for {name}.")
    values = properties(setting)
    selection = {key: set() for key in supported}
    for kind in ("logs", "metrics"):
        for record in rows(values.get(kind, []), kind):
            if type(record.get("enabled")) is not bool:
                raise ValueError("Every selected log or metric needs an explicit boolean enabled flag.")
            if not record["enabled"]:
                continue
            name, group = record.get("category"), record.get("categoryGroup")
            if bool(name) == bool(group) or (kind == "metrics" and group):
                raise ValueError("Expected one category or log group per enabled item.")
            key = "metrics" if kind == "metrics" else "log_groups" if group else "log_categories"
            item = name or group
            if not isinstance(item, str) or item not in supported[key]:
                raise ValueError(f"An enabled {key} entry is absent from the category export.")
            selection[key].add(item)
    if selection["log_categories"] and selection["log_groups"]:
        raise ValueError("The starter cannot represent a mix of explicit log categories and groups.")
    if not any(selection.values()):
        raise ValueError("The setting has no enabled categories to preserve.")
    return {"resource_diagnostic_categories": {key: sorted(items) for key, items in selection.items()}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("categories", type=Path)
    parser.add_argument("setting", type=Path)
    args = parser.parse_args()
    try:
        data = [json.loads(p.read_text(encoding="utf-8-sig")) for p in (args.categories, args.setting)]
        result = category_inputs(*data)
    except (ValueError, OSError) as error:
        parser.exit(2, f"Could not reproduce the diagnostic category selection: {error}\n")
    json.dump(result, sys.stdout, indent=2)
    print()


if __name__ == "__main__":
    main()
