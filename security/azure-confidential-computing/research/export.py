"""Create, review and publish one bounded aggregate in an Azure Blob research workspace."""
import argparse
import csv
import hashlib
import io
import json
import re
from uuid import UUID

from azure.core import MatchConditions
from azure.core.exceptions import ResourceExistsError
from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient


BINS = ("complete","partial","withdrawn")
MIN_CELL = 5
MAX_ROWS = 50000
SHA = re.compile(r"[0-9a-f]{64}\Z")


def encode(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":")).encode("ascii")


def aggregate(source):
    reader = csv.DictReader(source)
    if reader.fieldnames != ["subject_id","name","outcome"]:
        raise ValueError("Use the expected study source columns.")
    seen = set()
    counts = dict.fromkeys(BINS,0)
    for row in reader:
        subject = row["subject_id"]
        if not subject or subject in seen or len(seen) >= MAX_ROWS or row["outcome"] not in counts or None in row:
            raise ValueError("Invalid subject, duplicate, unknown outcome or row limit exceeded.")
        counts[row["outcome"]] += 1
        seen.add(subject)
    candidate = {"schema":"study-outcome-counts-v1", "subjects":len(seen), "counts":counts}
    validate_aggregate(candidate)
    return encode(candidate)


def validate_aggregate(value):
    if not isinstance(value,dict) or set(value) != {"schema","subjects","counts"} or value["schema"] != "study-outcome-counts-v1":
        raise ValueError("Only the approved aggregate schema can be exported.")
    counts = value["counts"]
    if (not isinstance(counts,dict) or set(counts) != set(BINS) or
            any(type(n) is not int or n < 0 or 0 < n < MIN_CELL or n > MAX_ROWS for n in counts.values()) or
            type(value["subjects"]) is not int or not MIN_CELL <= value["subjects"] <= MAX_ROWS or sum(counts.values()) != value["subjects"]):
        raise ValueError("Aggregate violates the fixed cell-size or count policy.")


def create_once(blob, data):
    try:
        blob.upload_blob(data,overwrite=False)
    except ResourceExistsError:
        if blob.download_blob().readall() != data:
            raise ValueError("The destination already holds a different decision or payload.")


def name(study, digest):
    if not SHA.fullmatch(digest):
        raise ValueError("Supply the candidate's SHA-256.")
    return f"{UUID(study)}/{digest}.json"


def propose(internal, study, source_name):
    blob = internal.get_blob_client("source",source_name)
    # Fetch one version bounded in size. Source values stay within the analysis process.
    props = blob.get_blob_properties()
    if props.size > 8*1024*1024:
        raise ValueError("The source exceeds the eight-MiB worked example.")
    data = blob.download_blob(etag=props.etag,match_condition=MatchConditions.IfNotModified).readall()
    payload = aggregate(io.StringIO(data.decode("utf-8-sig"),newline=""))
    digest = hashlib.sha256(payload).hexdigest()
    create_once(internal.get_blob_client("candidates",name(study,digest)),payload)
    return digest


def candidate(internal,study,digest):
    blob = internal.get_blob_client("candidates",name(study,digest))
    props = blob.get_blob_properties()
    if props.size > 8192:
        raise ValueError("Candidate exceeds the aggregate contract.")
    data = blob.download_blob(etag=props.etag,match_condition=MatchConditions.IfNotModified).readall()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError("The candidate differs from its reviewed digest.")
    value = json.loads(data)
    validate_aggregate(value)
    if data != encode(value):
        raise ValueError("Require the canonical aggregate representation.")
    return data


def review(internal,study,digest,decision):
    if decision not in ("allow","deny"):
        raise ValueError("Use allow or deny.")
    path = name(study,digest)
    if decision == "allow":
        candidate(internal,study,digest)
    create_once(internal.get_blob_client("reviews",path),encode({"study":str(UUID(study)),"digest":digest,"decision":decision}))


def publish(internal,release,study,digest):
    path = name(study,digest)
    decision = json.loads(internal.get_blob_client("reviews",path).download_blob().readall())
    if decision != {"study":str(UUID(study)),"digest":digest,"decision":"allow"}:
        raise ValueError("Publication requires approval for this exact study and digest.")
    payload = candidate(internal,study,digest)
    create_once(release.get_blob_client("released",path),payload)
    return path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--research-url",required=True)
    parser.add_argument("--study",required=True,help="Stable project UUID used to scope candidates and approvals.")
    commands = parser.add_subparsers(dest="action",required=True)
    proposal = commands.add_parser("propose")
    proposal.add_argument("--source",required=True,help="Existing blob name within the controlled source container.")
    inspect = commands.add_parser("inspect")
    inspect.add_argument("--digest",required=True)
    decision = commands.add_parser("review")
    decision.add_argument("--digest",required=True)
    decision.add_argument("--decision",choices=["allow","deny"],required=True)
    release = commands.add_parser("publish")
    release.add_argument("--digest",required=True)
    release.add_argument("--release-url",required=True)
    args = parser.parse_args()
    with DefaultAzureCredential() as credential, BlobServiceClient(args.research_url,credential=credential) as internal:
        if args.action == "propose":
            print(propose(internal,args.study,args.source))
        elif args.action == "inspect":
            print(candidate(internal,args.study,args.digest).decode("ascii"))
        elif args.action == "review":
            review(internal,args.study,args.digest,args.decision)
        else:
            with BlobServiceClient(args.release_url,credential=credential) as sink:
                print(publish(internal,sink,args.study,args.digest))


if __name__ == "__main__":
    main()
