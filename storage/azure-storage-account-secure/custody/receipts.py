"""Collect a supplied image and verify signed custody receipts in one Azure Blob container."""
import argparse
import base64
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
from tempfile import TemporaryFile
import re

from azure.core.exceptions import ResourceExistsError
from azure.identity import DefaultAzureCredential
from azure.storage.blob import ContainerClient
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey, Ed25519PublicKey


FIRST = "0" * 64
PREFIX = b"azurearchitecture-custody-v1\0"
SLUG = re.compile(r"[A-Za-z0-9][A-Za-z0-9_-]{0,63}\Z")
SHA = re.compile(r"[0-9a-f]{64}\Z")


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=True).encode()


def digest_chunks(chunks):
    digest = hashlib.sha256()
    for chunk in chunks:
        digest.update(chunk)
    return digest.hexdigest()


def validate_name(value):
    if not isinstance(value, str) or not SLUG.fullmatch(value):
        raise ValueError("Use a case or actor ID of 1–64 letters, digits, hyphens or underscores.")
    return value


class Case:
    def __init__(self, container, case, roster):
        self.container = container
        self.case = validate_name(case)
        self.prefix = f"cases/{case}/"
        self.roster = roster

    def image(self, sha):
        return self.container.get_blob_client(self.prefix + "objects/" + sha)

    def history(self):
        prefix = self.prefix + "receipts/"
        previous, holder, pending, image = FIRST, None, None, None
        history = []
        names = sorted(blob.name for blob in self.container.list_blobs(name_starts_with=prefix))
        for number, name in enumerate(names, 1):
            if name != f"{prefix}{number:08d}.json":
                raise ValueError("Missing or unexpected receipt number.")
            data = self.container.download_blob(name).readall()
            envelope = json.loads(data)
            event = envelope["event"]
            if (canonical(envelope) != data or set(envelope) != {"event","signature"} or
                    set(event) != {"case","number","previous","image","action","actor","recipient","utc"} or
                    event["case"] != self.case or event["number"] != number or event["previous"] != previous):
                raise ValueError("Invalid custody chain.")
            actor = validate_name(event["actor"])
            if actor not in self.roster:
                raise ValueError("Unrecognized custody signer.")
            self.roster[actor].verify(base64.b64decode(envelope["signature"], validate=True), PREFIX + canonical(event))
            if not SHA.fullmatch(event["image"]) or (image and image != event["image"]):
                raise ValueError("The evidence digest changed.")
            image = event["image"]
            holder, pending = self.transition(event["action"], actor, event["recipient"], holder, pending)
            previous = hashlib.sha256(data).hexdigest()
            history.append((event, previous))
        return history, holder, pending, image

    def transition(self, action, actor, recipient, holder, pending):
        if action == "collect" and holder is None and recipient is None:
            return actor, None
        if action == "offer" and holder == actor and pending is None and recipient in self.roster and recipient != actor:
            return holder, recipient
        if action == "accept" and pending == actor and recipient is None:
            return actor, None
        raise ValueError("Invalid custody transfer for the current holder and recipient.")

    def append(self, action, actor, key, previous, *, source=None, recipient=None):
        if actor not in self.roster or key.public_key().public_bytes_raw() != self.roster[actor].public_bytes_raw():
            raise ValueError("Signing key does not match the trusted roster.")
        history, holder, pending, image = self.history()
        if action == "collect":
            with TemporaryFile() as stream, Path(source).open("rb") as incoming:
                digest = hashlib.sha256()
                for block in iter(lambda: incoming.read(1024 * 1024), b""):
                    stream.write(block)
                    digest.update(block)
                image = digest.hexdigest()
                if history and history[0][0]["image"] != image:
                    raise ValueError("Case already contains a different image.")
                stream.seek(0)
                try:
                    self.image(image).upload_blob(stream, overwrite=False)
                except ResourceExistsError:
                    pass
        if not image or digest_chunks(self.image(image).download_blob().chunks()) != image:
            raise ValueError("The stored image failed independent digest verification.")
        head = history[-1][1] if history else FIRST
        if previous != head:
            for event, existing_head in history:
                if (event["previous"], event["action"], event["actor"], event["recipient"], event["image"]) == (
                        previous, action, actor, recipient, image):
                    return existing_head
            raise ValueError("Stale or unrecognized parent receipt.")
        self.transition(action, actor, recipient, holder, pending)
        number = len(history) + 1
        event = dict(case=self.case, number=number, previous=head, image=image, action=action,
                     actor=actor, recipient=recipient, utc=datetime.now(timezone.utc).isoformat())
        signature = key.sign(PREFIX + canonical(event))
        data = canonical({"event":event, "signature":base64.b64encode(signature).decode("ascii")})
        # The slot is create-only. Concurrent writers cannot replace a winning receipt.
        self.container.upload_blob(self.prefix + f"receipts/{number:08d}.json", data, overwrite=False)
        return hashlib.sha256(data).hexdigest()

    def verify(self, expected_head, expected_image):
        history, holder, pending, image = self.history()
        if not history or history[-1][1] != expected_head or image != expected_image:
            raise ValueError("The chain does not match the independently recorded head and image digest.")
        if digest_chunks(self.image(image).download_blob().chunks()) != expected_image:
            raise ValueError("Stored evidence digest mismatch.")
        return dict(image=image, head=expected_head, receipts=len(history), holder=holder, offered_to=pending)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--account-url", required=True)
    parser.add_argument("--case", required=True)
    parser.add_argument("--roster", type=Path, required=True, help="JSON mapping actor IDs to Ed25519 public PEM file paths")
    commands = parser.add_subparsers(dest="action", required=True)
    for action in ("collect", "offer", "accept"):
        command = commands.add_parser(action)
        command.add_argument("--actor", required=True)
        command.add_argument("--key", type=Path, required=True)
        if action == "collect":
            command.add_argument("--source", type=Path, required=True)
        else:
            command.add_argument("--previous", required=True)
        if action == "offer":
            command.add_argument("--recipient", required=True)
    verify = commands.add_parser("verify")
    verify.add_argument("--head", required=True)
    verify.add_argument("--image-digest", required=True)
    args = parser.parse_args()
    roster = {}
    for name, file in json.loads(args.roster.read_text()).items():
        key = serialization.load_pem_public_key((args.roster.parent / file).read_bytes())
        if not isinstance(key, Ed25519PublicKey):
            raise ValueError("The custodian roster requires Ed25519 public keys.")
        roster[validate_name(name)] = key
    with DefaultAzureCredential() as credential, ContainerClient(
            args.account_url, "evidence-custody", credential=credential) as container:
        case = Case(container, args.case, roster)
        if args.action == "verify":
            print(json.dumps(case.verify(args.head, args.image_digest), indent=2))
        else:
            key = serialization.load_pem_private_key(args.key.read_bytes(), password=None)
            if not isinstance(key, Ed25519PrivateKey):
                raise ValueError("Provide the custodian's Ed25519 signing key.")
            print(case.append(args.action, args.actor, key, getattr(args, "previous", FIRST),
                              source=getattr(args, "source", None), recipient=getattr(args, "recipient", None)))


if __name__ == "__main__":
    main()
