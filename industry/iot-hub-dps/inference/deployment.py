"""Render an IoT Edge deployment manifest for an existing camera module and the inference module."""
import argparse
import json
from pathlib import Path
import re


def render(image, account, model, camera, reader_client=None):
    if not re.fullmatch(r"[a-z0-9]{3,24}", account):
        raise ValueError("Invalid storage account name")
    if not re.fullmatch(r".+@sha256:[a-f0-9]{64}", image):
        raise ValueError("Pin the inference image with its registry digest")
    if camera is None:
        camera = {"version": "1.0", "status": "running", "restartPolicy": "always", "type": "docker", "settings": {
            "image": image, "createOptions": json.dumps({"Cmd": ["python", "-u", "camera.py"],
            "HostConfig": {"Binds": ["/var/lib/iotedge/camera:/frames:ro", "/var/lib/iotedge/camera-state:/state"]}})}}
    elif not isinstance(camera, dict) or "image" not in camera.get("settings", {}):
        raise ValueError("Supply a deployment-ready IoT Edge camera module definition")
    env = {"MODEL_ACCOUNT_URL": {"value": "https://" + account + ".blob.core.windows.net"}}
    if reader_client:
        env["AZURE_CLIENT_ID"] = {"value": reader_client}

    def docker(image_name, binds):
        return {"type": "docker", "settings": {"image": image_name, "createOptions": json.dumps(
            {"HostConfig": {"Binds": binds}})}}

    agent = docker("mcr.microsoft.com/azureiotedge-agent:1.6", [])
    hub = docker("mcr.microsoft.com/azureiotedge-hub:1.6", ["/var/lib/iotedge/feedback:/edgehub"])
    hub.update({"status": "running", "restartPolicy": "always", "env": {"storageFolder": {"value": "/edgehub"}}})
    module = docker(image, ["/var/lib/iotedge/inference:/state"])
    module.update({"version": "1.0", "status": "running", "restartPolicy": "always", "env": env})
    return {"modulesContent": {
        "$edgeAgent": {"properties.desired": {"schemaVersion": "1.1", "runtime": {
            "type": "docker", "settings": {"minDockerVersion": "v1.25"}},
            "systemModules": {"edgeAgent": agent, "edgeHub": hub}, "modules": {"camera": camera, "inference": module}}},
        "$edgeHub": {"properties.desired": {"schemaVersion": "1.1", "routes": {
            "images": "FROM /messages/modules/camera/outputs/frames INTO BrokeredEndpoint('/modules/inference/inputs/frames')",
            "feedback": "FROM /messages/modules/inference/outputs/predictions INTO $upstream"},
            "storeAndForwardConfiguration": {"timeToLiveSecs": 604800}}},
        "inference": {"properties.desired": {"model": model}}}}


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--image", required=True)
    cli.add_argument("--account", required=True)
    cli.add_argument("--model", type=Path, required=True)
    cli.add_argument("--camera", type=Path, help="Override the included camera-spool module definition")
    cli.add_argument("--reader-client")
    args = cli.parse_args()
    print(json.dumps(render(args.image, args.account, json.loads(args.model.read_text()),
                            json.loads(args.camera.read_text()) if args.camera else None, args.reader_client), indent=2))


if __name__ == "__main__":
    main()
