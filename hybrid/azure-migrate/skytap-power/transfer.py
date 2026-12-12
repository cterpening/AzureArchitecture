"""Stage a single approved Power backup and verify its contents on retrieval."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import tempfile

from azure.core import MatchConditions
from azure.core.exceptions import ResourceExistsError
from azure.storage.blob import BlobServiceClient

BLOCK = 8 * 1024 * 1024


def checksum(chunks):
    digest, length = sha256(), 0
    for block in chunks:
        digest.update(block)
        length += len(block)
    return digest.hexdigest(), length


def identify(platform, pilot, partition):
    if platform not in {"aix", "ibmi"} or not all(re.fullmatch("[a-zA-Z0-9][a-zA-Z0-9_.-]{0,62}", x) for x in (pilot, partition)):
        raise ValueError("Choose a platform and a short pilot and partition identifier.")
    return "/".join([platform, pilot, partition])


def stage(container, platform, pilot, partition, source):
    prefix = identify(platform, pilot, partition)
    with source.open("rb") as stream:
        digest, size = checksum(iter(lambda: stream.read(BLOCK), b""))
        if size == 0:
            raise ValueError("The supplied backup is empty.")
        stream.seek(0)
        image = container.get_blob_client(f"{prefix}/images/{digest}")
        try:
            image.upload_blob(stream, overwrite=False)
        except ResourceExistsError:
            pass
    properties = image.get_blob_properties()
    actual = checksum(image.download_blob(etag=properties.etag, match_condition=MatchConditions.IfNotModified).chunks())
    if actual != (digest, size):
        raise ValueError("Stored image has a different digest or length.")
    manifest = dict(platform=platform, pilot=pilot, partition=partition, sha256=digest, bytes=size)
    receipt = container.get_blob_client(f"{prefix}/manifest.json")
    raw = json.dumps(manifest, sort_keys=True).encode()
    try:
        receipt.upload_blob(raw, overwrite=False)
    except ResourceExistsError:
        if receipt.download_blob().readall() != raw:
            raise ValueError("This pilot already names a different backup.")
    return manifest


def retrieve(container, platform, pilot, partition, expected, destination):
    prefix = identify(platform, pilot, partition)
    if not re.fullmatch("[0-9a-f]{64}", expected):
        raise ValueError("Supply the SHA-256 from the source inventory.")
    manifest = json.loads(container.get_blob_client(f"{prefix}/manifest.json").download_blob().readall())
    if (manifest["platform"], manifest["pilot"], manifest["partition"], manifest["sha256"]) != (platform, pilot, partition, expected):
        raise ValueError("The manifest does not match the source inventory.")
    image = container.get_blob_client(f"{prefix}/images/{expected}")
    etag = image.get_blob_properties().etag
    temp = tempfile.NamedTemporaryFile(dir=destination.parent, prefix=".skytap-", delete=False)
    try:
        with temp:
            digest, length = sha256(), 0
            for chunk in image.download_blob(etag=etag, match_condition=MatchConditions.IfNotModified).chunks():
                digest.update(chunk)
                length += temp.write(chunk)
        if digest.hexdigest() != expected or length != manifest["bytes"]:
            raise ValueError("Retrieved image failed the checksum or length check.")
        destination.hardlink_to(temp.name)
    finally:
        Path(temp.name).unlink(missing_ok=True)
    return manifest


if __name__ == "__main__":
    from azure.identity import DefaultAzureCredential
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=["stage", "retrieve"])
    parser.add_argument("platform", choices=["aix", "ibmi"])
    parser.add_argument("pilot")
    parser.add_argument("partition")
    parser.add_argument("account_url")
    parser.add_argument("file", type=Path)
    parser.add_argument("--expected-sha256")
    args = parser.parse_args()
    if not re.fullmatch(r"https://[a-z0-9]{3,24}\.blob\.core\.windows\.net/?", args.account_url):
        parser.error("Supply the public Azure Blob account URL. Private DNS can resolve this name.")
    if args.operation == "retrieve" and not args.expected_sha256:
        parser.error("Retrieval requires --expected-sha256 from the original source.")
    container = BlobServiceClient(args.account_url, credential=DefaultAzureCredential()).get_container_client("skytap-power-pilot")
    if args.operation == "stage":
        result = stage(container, args.platform, args.pilot, args.partition, args.file)
    else:
        result = retrieve(container, args.platform, args.pilot, args.partition, args.expected_sha256, args.file)
    print(json.dumps(result, indent=2))
