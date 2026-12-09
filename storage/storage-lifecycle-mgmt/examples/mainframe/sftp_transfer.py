"""Exchange FB files with an approved SFTP server from an Azure-connected transfer host."""
import argparse
from contextlib import contextmanager
import errno
from pathlib import Path
import tempfile
import uuid

import paramiko

from transfer import archive, fingerprint, restore


@contextmanager
def connect(host, port, user, known_hosts, key):
    with paramiko.SSHClient() as client:
        client.load_host_keys(str(known_hosts))
        client.set_missing_host_key_policy(paramiko.RejectPolicy())
        client.connect(host, port=port, username=user, key_filename=str(key), timeout=15,
                       banner_timeout=15, auth_timeout=15, allow_agent=False, look_for_keys=False)
        with client.open_sftp() as sftp:
            yield sftp


def receive(sftp, service, remote, dataset, generation, lrecl):
    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp) / "input.bin"
        sftp.get(remote, str(path))
        return archive(service, path, dataset, generation, lrecl)


def return_file(sftp, service, remote, dataset, generation):
    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp) / "output.bin"
        manifest = restore(service, dataset, generation, path)
        expected = manifest["sha256"], manifest["bytes"]

        def compare_existing():
            with sftp.open(remote, "rb") as output:
                if fingerprint(output) != expected:
                    raise ValueError("The remote destination already contains different bytes")

        try:
            compare_existing()
            return manifest
        except OSError as error:
            if error.errno != errno.ENOENT:
                raise
        staged = remote + "." + uuid.uuid4().hex + ".partial"
        try:
            sftp.put(str(path), staged, confirm=True)
            with sftp.open(staged, "rb") as check:
                if fingerprint(check) != expected:
                    raise ValueError("SFTP staging file failed verification")
            try:
                # Standard SFTP rename requires the destination to be absent.
                sftp.rename(staged, remote)
            except OSError:
                compare_existing()
        finally:
            try:
                sftp.remove(staged)
            except OSError as error:
                if error.errno != errno.ENOENT:
                    raise
        return manifest


def main():
    from azure.identity import DefaultAzureCredential
    from azure.storage.blob import BlobServiceClient
    import json
    import re
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("direction", choices=("receive", "return"))
    parser.add_argument("--account", required=True)
    parser.add_argument("--dataset", required=True)
    parser.add_argument("--generation", required=True)
    parser.add_argument("--host", required=True)
    parser.add_argument("--port", type=int, default=22)
    parser.add_argument("--user", required=True)
    parser.add_argument("--known-hosts", type=Path, required=True)
    parser.add_argument("--ssh-key", type=Path, required=True)
    parser.add_argument("--remote-file", required=True)
    parser.add_argument("--lrecl", type=int)
    args = parser.parse_args()
    if not re.fullmatch("[a-z0-9]{3,24}", args.account):
        parser.error("Expected a commercial Azure storage account name")
    if args.direction == "receive" and args.lrecl is None:
        parser.error("--lrecl is required to receive a fixed-length file")
    with connect(args.host, args.port, args.user, args.known_hosts, args.ssh_key) as sftp:
        with DefaultAzureCredential() as cred, BlobServiceClient(f"https://{args.account}.blob.core.windows.net", credential=cred) as service:
            if args.direction == "receive":
                result = receive(sftp, service, args.remote_file, args.dataset, args.generation, args.lrecl)
            else:
                result = return_file(sftp, service, args.remote_file, args.dataset, args.generation)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
