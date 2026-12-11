"""Upload a file through the twin-configured TLS gateway and complete its IoT Hub correlation."""
import argparse
import os
from pathlib import Path
import re
from urllib.parse import parse_qs, quote

from azure.iot.device import IoTHubDeviceClient
from azure.storage.blob import BlobClient


def destination(info, gateway, approved_gateway, storage_host):
    if not re.fullmatch(r"[a-z0-9.-]+", gateway) or gateway != approved_gateway or info["hostName"] != storage_host:
        raise ValueError("Unexpected upload destination")
    container, blob, sas = info["containerName"], info["blobName"], info["sasToken"]
    if container != "uploads" or not blob or not sas.startswith("?") or "#" in sas or not parse_qs(sas[1:]).get("sig"):
        raise ValueError("Incomplete upload grant")
    # IoT Hub supplies a logical blob name and a signed query. Preserve the query verbatim.
    return f"https://{gateway}/{container}/{quote(blob, safe='/')}{sas}"


def upload(device, path, approved_gateway, storage_host, client=BlobClient.from_blob_url):
    gateway = device.get_twin()["desired"]["uploadGatewayHost"]
    info = device.get_storage_info_for_blob(path.name)
    correlation = info["correlationId"]
    try:
        url = destination(info, gateway, approved_gateway, storage_host)
        with path.open("rb") as source, client(url) as target:
            target.upload_blob(source, overwrite=True)
    except Exception:
        device.notify_blob_upload_status(correlation, False, 500, "Device could not complete the blob upload.")
        raise
    try:
        device.notify_blob_upload_status(correlation, True, 200, "Upload completed.")
    except Exception as error:
        raise RuntimeError(f"Blob uploaded. Retry the success notification for correlation {correlation}.") from error
    return correlation


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", type=Path)
    parser.add_argument("--gateway", required=True, help="Approved gateway DNS name provisioned for the device")
    parser.add_argument("--storage-host", required=True, help="Expected upload account blob hostname")
    args = parser.parse_args()
    device = IoTHubDeviceClient.create_from_connection_string(os.environ["IOTHUB_DEVICE_CONNECTION_STRING"])
    try:
        device.connect()
        print("Completed upload", upload(device, args.file, args.gateway, args.storage_host))
    finally:
        device.shutdown()


if __name__ == "__main__":
    main()
