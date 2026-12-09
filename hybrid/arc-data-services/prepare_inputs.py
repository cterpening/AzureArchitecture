"""Generate IaC parameters from the public properties of a prepared Arc installation."""

import argparse
import json
from pathlib import Path
import re


def inputs(custom, extension, control, mcr_image_tag=None):
    location = custom.get("properties", custom)
    config = extension.get("properties", extension)
    custom_id = custom["id"]
    extension_id = extension["id"]
    custom_pattern = r"(/subscriptions/[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}/resourceGroups/[^/]+)/providers/Microsoft\.ExtendedLocation/customLocations/[^/]+"
    match = re.fullmatch(custom_pattern, custom_id, re.I)
    if not match or not location.get("namespace"):
        raise ValueError("Supply a full custom location with a Kubernetes namespace.")
    host = location["hostResourceId"]
    if not re.fullmatch(re.escape(match[1]) + r"/providers/Microsoft\.Kubernetes/connectedClusters/[^/]+", host, re.I):
        raise ValueError("The custom location must point to an Arc-enabled cluster in the same resource group.")
    if (config.get("extensionType", "").lower() != "microsoft.arcdataservices"
            or not re.fullmatch(re.escape(host) + r"/providers/Microsoft\.KubernetesConfiguration/extensions/[^/]+", extension_id, re.I)
            or extension_id.lower() not in [eid.lower() for eid in location["clusterExtensionIds"]]):
        raise ValueError("The custom location must include this cluster's microsoft.arcdataservices extension.")
    if any(entry.get("provisioningState", "").lower() != "succeeded" for entry in [location, config]):
        raise ValueError("Wait for the custom location and extension to reach Succeeded.")

    settings = config.get("configurationSettings") or {}
    bootstrapper = settings.get("systemDefaultValues.image")
    if bootstrapper:
        image_match = re.fullmatch(r"([^/]+)/(.+)/[^/:@]+:([\w][\w.-]{0,127})", bootstrapper)
        if not image_match or (mcr_image_tag and mcr_image_tag != image_match[3]):
            raise ValueError("Use the tagged bootstrapper image configured by the extension.")
        registry, repository, tag = image_match.groups()
    else:
        if not mcr_image_tag:
            raise ValueError(f"Look up the MCR image tag for installed extension version {config.get('version')} and pass --mcr-image-tag.")
        registry, repository, tag = "mcr.microsoft.com", "arcdata", mcr_image_tag
    if tag.lower() == "latest":
        raise ValueError("Supply the pinned tag for the installed extension version.")

    controller_image = dict(registry=registry, repository=repository, imageTag=tag,
                            imagePullPolicy=settings.get("systemDefaultValues.imagePullPolicy", "Always"))
    return dict(location=custom["location"], custom_location_id=custom_id, controller_profile=control,
                controller_image=controller_image)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("custom-location", "extension", "control"):
        parser.add_argument("--" + name, type=Path, required=True)
    parser.add_argument("--mcr-image-tag", help="Tag paired with the installed extension when its image setting is absent.")
    parser.add_argument("--format", choices=("terraform", "bicep"), required=True)
    args = parser.parse_args()

    try:
        custom, extension, control = [
            json.loads(path.read_text(encoding="utf-8-sig"))
            for path in (args.custom_location, args.extension, args.control)
        ]
        values = inputs(custom, extension, control, args.mcr_image_tag)
    except (ValueError, KeyError, OSError) as error:
        parser.exit(2, f"{error}\n")
    if args.format == "bicep":
        names = dict(location="location", custom_location_id="customLocationId", controller_profile="controllerProfile",
                     controller_image="controllerImage")
        values = {"$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
                  "contentVersion": "1.0.0.0", "parameters": {names[key]: {"value": value} for key, value in values.items()}}
    print(json.dumps(values, indent=2))


if __name__ == "__main__":
    main()
