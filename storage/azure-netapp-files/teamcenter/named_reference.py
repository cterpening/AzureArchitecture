"""Create a CAD test article and compare independent Teamcenter named-reference exports."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import socket
import struct
import uuid


def fixture(path):
    """Emit a uniquely marked binary STL tetrahedron, with outward-facing triangles."""
    a, b, c, d = (0, 0, 0), (12, 0, 0), (0, 12, 0), (0, 0, 12)
    normal = 3 ** -0.5
    faces = [((0, 0, -1), a, c, b), ((0, -1, 0), a, b, d),
             ((-1, 0, 0), a, d, c), ((normal, normal, normal), b, c, d)]
    with path.open("xb") as dst:
        dst.write(f"Teamcenter FMS verification {uuid.uuid4()}".encode().ljust(80, b" "))
        dst.write(struct.pack("<I", len(faces)))
        for direction, first, second, third in faces:
            dst.write(struct.pack("<12fH", *direction, *first, *second, *third, 0))


def reference(path, revision_uid, dataset_uid, file_uid, named_reference, client, fsc):
    fields = {"revision_uid": revision_uid, "dataset_uid": dataset_uid, "file_uid": file_uid,
              "named_reference": named_reference, "client": client, "fsc": fsc}
    if any(not value.strip() for value in fields.values()):
        raise ValueError("Provide the Teamcenter object UIDs, named reference, client and observed FSC.")
    digest = hashlib.sha256()
    size = 0
    with path.open("rb") as src:
        for data in iter(lambda: src.read(1024 * 1024), b""):
            digest.update(data)
            size += len(data)
    if not size:
        raise ValueError("The named reference cannot be empty.")
    return {**fields, "recording_host": socket.gethostname(), "bytes": size, "sha256": digest.hexdigest(), "local_path": str(path.resolve()),
            "time_utc": datetime.now(timezone.utc).isoformat()}


def compare(original, observed, failover):
    for key in ("revision_uid", "dataset_uid", "file_uid", "named_reference", "bytes", "sha256"):
        if original[key] != observed[key]:
            raise ValueError(f"Named-reference mismatch for {key}")
    if (original["client"].strip().casefold() == observed["client"].strip().casefold()
            or original["recording_host"].casefold() == observed["recording_host"].casefold()):
        raise ValueError("Record the export from an independent Teamcenter client.")
    if failover and original["fsc"].strip().casefold() == observed["fsc"].strip().casefold():
        raise ValueError("Failover verification needs the recovery FSC reported by the server logs.")


def write_receipt(path, value):
    with path.open("x", encoding="utf-8") as dst:
        json.dump(value, dst, indent=2)
        dst.write("\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    create = sub.add_parser("fixture")
    create.add_argument("path", type=Path)
    for action in ("record", "verify"):
        cmd = sub.add_parser(action)
        cmd.add_argument("path", type=Path)
        cmd.add_argument("--receipt", type=Path, required=True)
        for field in ("revision-uid", "dataset-uid", "file-uid", "named-reference", "client", "fsc"):
            cmd.add_argument("--" + field, required=True)
        if action == "verify":
            cmd.add_argument("--verification", type=Path, required=True)
            cmd.add_argument("--after-failover", action="store_true")
    args = parser.parse_args()
    if args.action == "fixture":
        fixture(args.path)
        return
    observed = reference(args.path, args.revision_uid, args.dataset_uid, args.file_uid,
                         args.named_reference, args.client, args.fsc)
    if args.action == "record":
        write_receipt(args.receipt, observed)
    else:
        with args.receipt.open(encoding="utf-8") as src:
            recorded = json.load(src)
        compare(recorded, observed, args.after_failover)
        write_receipt(args.verification, {"checked_in": recorded, "retrieved": observed,
                                         "after_failover": args.after_failover})
        print(f"Matched {observed['bytes']} bytes, named reference and identifiers on {observed['client']}.")


if __name__ == "__main__":
    main()
