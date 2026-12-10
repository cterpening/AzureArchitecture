"""Archive and restore fixed-length mainframe files and publish optional UTF-8 record views."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import tempfile
from urllib.parse import urlsplit

from azure.core import MatchConditions
from azure.core.exceptions import ResourceExistsError, ResourceNotFoundError
from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient

RAW = "mainframe-raw"
RECORDS = "mainframe-records"
CHUNK = 1024 * 1024


def canonical(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")


def manifest_name(dataset, generation):
    for value in (dataset, generation):
        if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,127}", value):
            raise ValueError("Use alphanumeric dataset and generation identifiers with optional dots, underscores and hyphens.")
    return f"datasets/{dataset}/{generation}.json"


def fingerprint(stream):
    stream.seek(0)
    digest = hashlib.sha256()
    length = 0
    while block := stream.read(CHUNK):
        digest.update(block)
        length += len(block)
    stream.seek(0)
    return digest.hexdigest(), length


def store_once(blob, stream, expected, size):
    try:
        blob.upload_blob(stream, overwrite=False, length=size)
    except ResourceExistsError:
        pass
    # Verify the committed object independently, including an existing object on replay.
    check = hashlib.sha256()
    download = blob.download_blob()
    count = 0
    for block in download.chunks():
        count += len(block)
        check.update(block)
    if count != size or check.hexdigest() != expected:
        raise ValueError("Stored bytes disagree with the transfer digest")


def archive(service, source, dataset, generation, lrecl):
    name = manifest_name(dataset, generation)
    if not 1 <= lrecl <= 32760:
        raise ValueError("LRECL must be between 1 and 32760")
    raw = service.get_container_client(RAW)
    with source.open("rb") as original, tempfile.TemporaryFile() as stream:
        shutil.copyfileobj(original, stream, length=CHUNK)
        digest, size = fingerprint(stream)
        if size % lrecl:
            raise ValueError("The file ends within a fixed-length record")
        store_once(raw.get_blob_client("objects/" + digest), stream, digest, size)
    manifest = {"format": "FB", "dataset": dataset, "generation": generation, "lrecl": lrecl,
                "records": size // lrecl, "bytes": size, "sha256": digest}
    target = raw.get_blob_client(name)
    content = canonical(manifest)
    try:
        target.upload_blob(content, overwrite=False)
    except ResourceExistsError:
        if target.download_blob().readall() != content:
            raise ValueError("That dataset generation already names different bytes or a different record format")
    return manifest


def fetch(service, dataset, generation, output):
    raw = service.get_container_client(RAW)
    m = json.loads(raw.get_blob_client(manifest_name(dataset, generation)).download_blob().readall())
    if (m["dataset"] != dataset or m["generation"] != generation or m["format"] != "FB"
            or not re.fullmatch(r"[0-9a-f]{64}", m["sha256"]) or not 1 <= m["lrecl"] <= 32760
            or m["records"] < 0 or m["bytes"] != m["records"] * m["lrecl"]):
        raise ValueError("Invalid archive manifest")
    blob = raw.get_blob_client("objects/" + m["sha256"])
    etag = blob.get_blob_properties().etag
    blob.download_blob(etag=etag, match_condition=MatchConditions.IfNotModified).readinto(output)
    if fingerprint(output) != (m["sha256"], m["bytes"]):
        raise ValueError("Restored bytes disagree with the manifest")
    return m


def restore(service, dataset, generation, path):
    # A same-directory hard link publishes only a fully verified file and never replaces another file.
    with tempfile.NamedTemporaryFile(mode="w+b", dir=path.parent, delete=False) as temp:
        name = Path(temp.name)
    try:
        with name.open("w+b") as out:
            manifest = fetch(service, dataset, generation, out)
        try:
            os.link(name, path)
        except FileExistsError:
            with path.open("rb") as old:
                if fingerprint(old) != (manifest["sha256"], manifest["bytes"]):
                    raise ValueError("Restore destination already contains different data")
        return manifest
    finally:
        name.unlink(missing_ok=True)


def validate_layout(layout, lrecl):
    if layout.get("encoding") not in ("cp037", "cp500"):
        raise ValueError("Choose the source EBCDIC code page cp037 or cp500")
    fields = layout["fields"]
    names = set()
    length = 0
    for field in fields:
        name, width, kind = field["name"], field["bytes"], field["type"]
        if not isinstance(name, str) or not name or name in names or type(width) is not int or width < 1:
            raise ValueError("Fields require distinct names and positive integer widths")
        names.add(name)
        length += width
        if kind == "packed":
            scale = field.get("scale", 0)
            if type(scale) is not int or not 0 <= scale <= 2 * width - 1:
                raise ValueError("Invalid packed decimal scale")
        elif kind != "text":
            raise ValueError("Supported field types are text and packed")
    if not fields or length != lrecl:
        raise ValueError("Field widths must add up to the archived LRECL")


def decode_record(record, layout):
    output, offset = {}, 0
    for field in layout["fields"]:
        end = offset + field["bytes"]
        data = record[offset:end]
        offset = end
        if field["type"] == "text":
            value = data.decode(layout["encoding"]).rstrip(" ")
        else:
            packed = data.hex()
            digits, sign = packed[:-1], packed[-1]
            if not digits.isdigit() or sign not in "cdf":
                raise ValueError("Invalid packed decimal digits or unsupported sign nibble")
            scale = field.get("scale", 0)
            integer = (digits[:-scale] if scale else digits).lstrip("0") or "0"
            value = ("-" if sign == "d" else "") + integer + ("." + digits[-scale:] if scale else "")
        output[field["name"]] = value
    return output


def convert(service, dataset, generation, layout):
    with tempfile.TemporaryFile() as raw, tempfile.TemporaryFile() as converted:
        m = fetch(service, dataset, generation, raw)
        validate_layout(layout, m["lrecl"])
        while record := raw.read(m["lrecl"]):
            converted.write(canonical(decode_record(record, layout)) + b"\n")
        digest, size = fingerprint(converted)
        layout_id = hashlib.sha256(canonical(layout)).hexdigest()
        key = f"datasets/{dataset}/{generation}/{layout_id}.ndjson"
        store_once(service.get_blob_client(RECORDS, key), converted, digest, size)
        return {"blob": key, "records": m["records"], "sha256": digest}


def load_ledger(service, dataset, generation, previous, expected_accounts, expected_total_cents):
    """Publish the reconciled account balances and their source checkpoint in one blob write."""
    if not re.fullmatch(r"G[0-9]{4}V00", generation):
        raise ValueError("Use a GnnnnV00 ledger generation")
    if previous is not None and (not re.fullmatch(r"G[0-9]{4}V00", previous)
                                 or int(generation[1:5]) != int(previous[1:5]) + 1):
        raise ValueError("An incremental load requires the immediately preceding generation")

    layout = json.loads(Path(__file__).with_name("layout.json").read_text(encoding="utf-8"))
    with tempfile.TemporaryFile() as source:
        manifest = fetch(service, dataset, generation, source)
        validate_layout(layout, manifest["lrecl"])
        changes = {}
        while record := source.read(manifest["lrecl"]):
            row = decode_record(record, layout)
            account = row["account"]
            if not account or account in changes:
                raise ValueError("A generation must have a distinct nonempty key for each account")
            # The fixed copybook has exactly two decimal places. Keep all arithmetic in cents.
            changes[account] = int(row["amount"].replace(".", ""))

    target = service.get_blob_client(RECORDS, f"ledgers/{dataset}/current.json")
    try:
        download = target.download_blob()
    except ResourceNotFoundError:
        current, etag = None, None
    else:
        current, etag = json.loads(download.readall()), download.properties.etag

    receipt = {"dataset": dataset, "generation": generation, "previous": previous,
               "source_sha256": manifest["sha256"], "source_rows": manifest["records"],
               "accounts": expected_accounts, "total_cents": expected_total_cents}
    if current and current["receipt"]["generation"] == generation:
        if receipt != current["receipt"]:
            raise ValueError("Replay disagrees with the committed ledger receipt")
        return receipt
    checkpoint = current["receipt"]["generation"] if current is not None else None
    if checkpoint != previous:
        raise ValueError("Previous generation disagrees with the committed ledger checkpoint")
    balances = current["balances_cents"] if current is not None else {}
    balances.update(changes)
    if len(balances) != expected_accounts or sum(balances.values()) != expected_total_cents:
        raise ValueError("Target count or amount disagrees with the source control totals")
    payload = canonical({"receipt": receipt, "balances_cents": balances})
    if etag is None:
        target.upload_blob(payload, overwrite=False)
    else:
        target.upload_blob(payload, overwrite=True, etag=etag, match_condition=MatchConditions.IfNotModified)
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--account-url", required=True)
    parser.add_argument("--dataset", required=True)
    parser.add_argument("--generation", required=True)
    commands = parser.add_subparsers(dest="command", required=True)
    put = commands.add_parser("archive")
    put.add_argument("file", type=Path)
    put.add_argument("--lrecl", type=int, required=True)
    commands.add_parser("restore").add_argument("file", type=Path)
    commands.add_parser("convert").add_argument("layout", type=Path)
    ledger = commands.add_parser("load-ledger", help="publish a reconciled account balance snapshot")
    ledger.add_argument("--previous", help="preceding GnnnnV00 generation for an incremental load")
    ledger.add_argument("--expected-accounts", type=int, required=True)
    ledger.add_argument("--expected-total-cents", type=int, required=True)
    args = parser.parse_args()
    endpoint = urlsplit(args.account_url)
    if (endpoint.scheme != "https" or not re.fullmatch(r"[a-z0-9]{3,24}\.blob\.core\.windows\.net", endpoint.netloc)
            or endpoint.path not in ("", "/") or endpoint.query or endpoint.fragment):
        parser.error("Supply the commercial Azure Blob account HTTPS endpoint")
    with DefaultAzureCredential() as credential, BlobServiceClient(args.account_url, credential=credential) as service:
        if args.command == "archive":
            result = archive(service, args.file, args.dataset, args.generation, args.lrecl)
        elif args.command == "restore":
            result = restore(service, args.dataset, args.generation, args.file)
        elif args.command == "convert":
            result = convert(service, args.dataset, args.generation, json.loads(args.layout.read_text(encoding="utf-8")))
        else:
            result = load_ledger(service, args.dataset, args.generation, args.previous,
                                 args.expected_accounts, args.expected_total_cents)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
