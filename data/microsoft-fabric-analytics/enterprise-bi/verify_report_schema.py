"""Validate the actual report, semantic-model settings and report binding against Microsoft's public JSON schemas."""
from functools import cache
import json
from pathlib import Path
from urllib.parse import urlsplit
from urllib.request import urlopen
from jsonschema import validators
from referencing import Registry, Resource
from referencing.jsonschema import DRAFT7

ROOT = Path(__file__).resolve().parent


@cache
def schema(url):
    parts = urlsplit(url)
    if parts.scheme != "https" or parts.netloc != "developer.microsoft.com" or not parts.path.startswith("/json-schemas/"):
        raise ValueError("Unexpected schema origin: " + url)
    with urlopen(url, timeout=30) as response:
        return json.load(response)


if __name__ == "__main__":
    registry = Registry(retrieve=lambda url: Resource.from_contents(schema(url), default_specification=DRAFT7))
    sources = list((ROOT/"RetailOverview.Report"/"definition").rglob("*.json"))
    sources += [ROOT/"RetailOverview.Report"/"definition.pbir", ROOT/"RetailMetrics.SemanticModel"/"definition.pbism"]
    for path in sources:
        value = json.loads(path.read_text())
        url = value["$schema"]
        spec = schema(url)
        current = registry.with_resource(url, Resource.from_contents(spec, default_specification=DRAFT7))
        validator = validators.validator_for(spec)(spec, registry=current)
        validator.validate(value)
    print(f"Microsoft schemas validated all {len(sources)} report and model settings files.")
