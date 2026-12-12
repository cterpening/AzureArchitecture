"""Stage and independently reconcile one closed LIBER*IRIS pilot data set."""
import argparse
import csv
from decimal import Decimal
from hashlib import sha256
import json
from pathlib import Path
import re
import sqlite3
import sys
from tempfile import TemporaryDirectory

from azure.core import MatchConditions
from azure.core.exceptions import ResourceExistsError, ResourceModifiedError, ResourceNotFoundError
from azure.storage.blob import BlobBlock, BlobServiceClient

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT.parent))
from transfer import RAW, canonical, decode_record, fingerprint, manifest_name, validate_layout

LRECL = 25
LAYOUT = json.loads((ROOT / "layout.json").read_text())


def raw_records(source):
    validate_layout(LAYOUT, LRECL)
    with source.open("rb") as stream:
        while record := stream.read(LRECL):
            if len(record) != LRECL:
                raise ValueError("Partial 25-byte FB record.")
            row = decode_record(record, LAYOUT)
            if not re.fullmatch("[A-Z0-9]{1,8}", row["account"]):
                raise ValueError("Unexpected account key or source CCSID.")
            yield row["account"], row["name"], int(Decimal(row["credit"]) * 100)


def stage(container, source, dataset, generation, expected, block_bytes=8*1024*1024, after_block=None):
    marker_name = "liber-iris/" + manifest_name(dataset, generation)
    if block_bytes < 1 or not re.fullmatch("[a-f0-9]{64}", expected):
        raise ValueError("Supply an original binary SHA-256 and a positive block size.")
    with source.open("rb") as stream:
        digest, size = fingerprint(stream)
        if digest != expected or not size or size % LRECL or (size + block_bytes - 1) // block_bytes > 50000:
            raise ValueError("Image digest, fixed-record size or block count differs from the pilot contract.")
        target = container.get_blob_client("liber-iris/objects/" + digest)
        reused = written = 0
        if not target.exists():
            try:
                _, pending = target.get_block_list(block_list_type="all")
            except ResourceNotFoundError:
                pending = []
            available = {x.id: x.size for x in pending}
            sequence = []
            stream.seek(0)
            while chunk := stream.read(block_bytes):
                block_id = sha256(len(sequence).to_bytes(4, "big") + chunk).hexdigest()
                block = BlobBlock(block_id=block_id)
                sequence.append(block)
                if available.get(block_id) == len(chunk):
                    reused += 1
                else:
                    target.stage_block(block_id, chunk, validate_content=True)
                    written += 1
                if after_block:
                    after_block(len(sequence))
            try:
                target.commit_block_list(sequence, match_condition=MatchConditions.IfMissing)
            except (ResourceExistsError, ResourceModifiedError):
                pass
        props = target.get_blob_properties()
        check = sha256()
        for chunk in target.download_blob(etag=props.etag, match_condition=MatchConditions.IfNotModified).chunks():
            check.update(chunk)
        if check.hexdigest() != digest or props.size != size:
            raise ValueError("Azure staging verification failed.")
        manifest = {"dataset": dataset, "generation": generation, "sha256": digest, "bytes": size, "records": size//LRECL,
                    "ccsid": 37, "lrecl": LRECL, "copybookSha256": sha256((ROOT/"ACCOUNTS.cpy").read_text().encode()).hexdigest()}
        blob = container.get_blob_client(marker_name)
        try:
            blob.upload_blob(canonical(manifest), overwrite=False)
        except ResourceExistsError:
            if blob.download_blob().readall() != canonical(manifest):
                raise ValueError("The same generation refers to a different approved extraction.")
    return {"manifest": manifest, "newBlocks": written, "reusedBlocks": reused}


def reconcile(raw, target_csv):
    with TemporaryDirectory() as directory:
        db = sqlite3.connect(Path(directory)/"counts.db")
        try:
            for table in ("source", "target"):
                db.execute(f"CREATE TABLE {table}(id TEXT PRIMARY KEY,name TEXT NOT NULL,cents INTEGER NOT NULL)")
            db.executemany("INSERT INTO source VALUES(?,?,?)", raw_records(raw))
            with target_csv.open(encoding="utf-8-sig", newline="") as file:
                reader = csv.DictReader(file)
                if reader.fieldnames != ["ACCOUNT_ID","ACCOUNT_NAME","CREDIT_AMOUNT"]:
                    raise ValueError("Unexpected LIBER*IRIS target export header.")
                for r in reader:
                    if not re.fullmatch(r"-?[0-9]{1,7}\.[0-9]{2}", r["CREDIT_AMOUNT"]):
                        raise ValueError("Target credit value does not have the source scale.")
                    db.execute("INSERT INTO target VALUES(?,?,?)", (r["ACCOUNT_ID"],r["ACCOUNT_NAME"],int(Decimal(r["CREDIT_AMOUNT"])*100)))
            count, cents = db.execute("SELECT COUNT(*),COALESCE(SUM(cents),0) FROM source").fetchone()
            if (not count or db.execute("SELECT * FROM source EXCEPT SELECT * FROM target LIMIT 1").fetchone()
                    or db.execute("SELECT * FROM target EXCEPT SELECT * FROM source LIMIT 1").fetchone()):
                raise ValueError("Target rows, Unicode text or exact decimal amounts differ from the binary source.")
            return {"records": count,"creditMinorUnits": cents, "negativeCredits": db.execute("SELECT COUNT(*) FROM source WHERE cents<0").fetchone()[0]}
        finally:
            db.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="mode", required=True)
    push = sub.add_parser("stage")
    push.add_argument("source", type=Path)
    push.add_argument("account_url")
    push.add_argument("dataset")
    push.add_argument("generation")
    push.add_argument("source_sha256")
    verify = sub.add_parser("compare")
    verify.add_argument("source", type=Path)
    verify.add_argument("target_csv", type=Path)
    args = parser.parse_args()
    if args.mode == "stage":
        from azure.identity import DefaultAzureCredential
        if not re.fullmatch(r"https://[a-z0-9]{3,24}\.blob\.core\.windows\.net/?", args.account_url):
            parser.error("Use the Azure public-cloud storage account Blob endpoint with private DNS where configured.")
        with BlobServiceClient(args.account_url, credential=DefaultAzureCredential()) as client:
            output = stage(client.get_container_client(RAW), args.source, args.dataset, args.generation, args.source_sha256)
    else:
        output = reconcile(args.source, args.target_csv)
    print(json.dumps(output, indent=2))
