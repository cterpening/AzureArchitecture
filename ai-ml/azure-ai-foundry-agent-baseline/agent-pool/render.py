"""Render the AKS workload to stdout from a JSON settings file."""

import argparse
import json
import re
from pathlib import Path
from string import Template
from uuid import UUID


def render(settings):
    values = dict(settings)
    for name in ("FACTORY_CLIENT_ID", "AUDIENCE"):
        values[name] = str(UUID(values[name]))
    for name in (
        "OPENAI_NAME",
        "SEARCH_NAME",
        "SEARCH_INDEX",
        "COSMOS_NAME",
        "DATABASE",
    ):
        if not re.fullmatch(r"[a-z][a-z0-9-]{1,61}[a-z0-9]", values[name]):
            raise ValueError(f"Invalid service or resource name in {name}.")
    for name in ("EMBEDDING", "SELECTOR"):
        if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9_.-]{0,63}", values[name]):
            raise ValueError(f"Invalid deployment name in {name}.")
    if not re.fullmatch(
        r"[a-z0-9]{5,50}\.azurecr\.io/(?:[a-z0-9]+(?:[._/-][a-z0-9]+)*)@sha256:[0-9a-f]{64}",
        values["IMAGE"],
    ):
        raise ValueError("Use a digest-pinned Azure Container Registry image.")
    dimension = int(values["DIMENSIONS"])
    if not 2 <= dimension <= 3072:
        raise ValueError("Expected an embedding dimension between 2 and 3072.")
    values["DIMENSIONS"] = str(dimension)
    return Template(Path(__file__).with_name("workload.yaml").read_text()).substitute(
        values
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("settings", type=Path)
    print(render(json.loads(parser.parse_args().settings.read_text())), end="")
