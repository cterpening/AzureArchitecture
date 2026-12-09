"""Train, evaluate and publish a version or run the same ingestion worker locally."""
import argparse
import json
from pathlib import Path

from azure.ai.documentintelligence import DocumentIntelligenceAdministrationClient, DocumentIntelligenceClient
from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient
from forms import FIELDS, HOLDOUT, TRAIN, render
from workflow import API, TRAINING, RELEASES, publish, scan


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("publish", "scan", "sample", "fixtures"))
    parser.add_argument("--settings", type=Path)
    parser.add_argument("--model-id")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.action == "fixtures":
        if args.output is None:
            parser.error("fixtures requires --output for a new directory")
        args.output.mkdir()
        for name, rows in (("train", TRAIN), ("holdout", HOLDOUT)):
            folder = args.output / name
            folder.mkdir()
            truth = {}
            for i, values in enumerate(rows, 1):
                filename = f"transfer-{i}.png"
                (folder / filename).write_bytes(render(*values))
                truth[filename] = dict(zip(FIELDS, values))
            (folder / "expected.json").write_text(json.dumps(truth, indent=2), encoding="utf-8")
        return
    if args.action == "sample":
        if args.output is None:
            parser.error("sample requires --output")
        with args.output.open("xb") as out:
            out.write(render(*HOLDOUT[0]))
        return
    if not args.model_id or not args.settings:
        parser.error("supply --model-id and --settings")
    cfg = json.loads(args.settings.read_text(encoding="utf-8-sig"))
    with DefaultAzureCredential() as auth, BlobServiceClient(cfg["blob_endpoint"], auth) as blobs, DocumentIntelligenceClient(
        cfg["document_endpoint"], auth, api_version=API
    ) as client, DocumentIntelligenceAdministrationClient(cfg["document_endpoint"], auth, api_version=API) as admin:
        if args.action == "scan":
            print(scan(admin, client, blobs, args.model_id))
        else:
            result = publish(admin, client, blobs.get_container_client(TRAINING), blobs.get_container_client(RELEASES), args.model_id)
            print(json.dumps(result))


if __name__ == "__main__":
    main()
