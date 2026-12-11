"""Use signed Azure Blob requests, a loopback TLS gateway, and an IoT Hub protocol fixture."""
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import ipaddress
from pathlib import Path
import ssl
import sys
from tempfile import TemporaryDirectory
from threading import Thread
import unittest
from urllib.parse import unquote, urlsplit
import uuid

from azure.core.exceptions import HttpResponseError, ResourceExistsError
from azure.storage.blob import BlobClient, BlobServiceClient, BlobSasPermissions, generate_blob_sas
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import NameOID
import requests

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from device import upload

ORIGIN = "http://127.0.0.1:18109/devstoreaccount1"
KEY = "Eby8vdM02xNOcqFlqUwJPLlmEtlCDXJ1OUzFT50uSRZ6IFsuFq2UVErCz4I6tq/K1SZFPTOtr/KBHBeksoGMGw=="
HOST = "deviceuploadsabc.blob.core.windows.net"
GATEWAY = "uploads.example.net"


def tls_context(folder):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "loopback-upload")])
    now = datetime.now(timezone.utc)
    cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(key.public_key())
            .serial_number(x509.random_serial_number()).not_valid_before(now - timedelta(minutes=1))
            .not_valid_after(now + timedelta(hours=1))
            .add_extension(x509.SubjectAlternativeName([x509.IPAddress(ipaddress.ip_address("127.0.0.1"))]), critical=False)
            .add_extension(x509.BasicConstraints(ca=True, path_length=None), critical=True)
            .sign(key, hashes.SHA256()))
    pem = folder / "tls.pem"
    pem.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    private = folder / "key.pem"
    private.write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(pem, private)
    return ctx, str(pem)


@contextmanager
def ingress(context, private, seen):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_PUT(self):
            seen.append(self.path)
            data = self.rfile.read(int(self.headers["Content-Length"]))
            if private:
                headers = {k: v for k, v in self.headers.items() if k.lower().startswith("x-ms-") or k.lower() == "content-type"}
                response = requests.put(ORIGIN + self.path, data=data, headers=headers, timeout=10)
                self.send_response(response.status_code)
                for k, v in response.headers.items():
                    if k.lower().startswith("x-ms-") or k.lower() == "etag":
                        self.send_header(k, v)
            else:
                self.send_response(403)
                self.send_header("x-ms-error-code", "AuthorizationFailure")
            self.end_headers()
    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        server.socket = context.wrap_socket(server.socket, server_side=True)
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield f"https://127.0.0.1:{server.server_port}"
        finally:
            server.shutdown()
            thread.join()


class Hub:
    def __init__(self, storage):
        self.storage = storage
        self.twin = {"desired": {"uploadGatewayHost": GATEWAY}}
        self.status = []
        self.notifications = []
        self.grants = {}

    def get_twin(self):
        return self.twin

    def get_storage_info_for_blob(self, name):
        blob = "meter-01/" + name
        sas = generate_blob_sas("devstoreaccount1", "uploads", blob, account_key=KEY,
                                permission=BlobSasPermissions(create=True, write=True),
                                expiry=datetime.now(timezone.utc) + timedelta(minutes=15))
        correlation = str(uuid.uuid4())
        self.grants[correlation] = {"hostName": HOST, "containerName": "uploads", "blobName": blob,
                                    "sasToken": "?" + sas, "correlationId": correlation}
        return self.grants[correlation]

    def notify_blob_upload_status(self, correlation, success, code, description):
        self.status.append((correlation, success, code))
        if success:
            blob = self.grants[correlation]["blobName"]
            props = self.storage.get_blob_client(blob).get_blob_properties()
            self.notifications.append({"deviceId": "meter-01", "blobName": blob, "blobSizeInBytes": props.size})


class UploadTest(unittest.TestCase):
    def test_private_transfer_and_public_denial(self):
        service = BlobServiceClient(ORIGIN, credential=KEY)
        container = service.get_container_client("uploads")
        try:
            container.create_container()
        except ResourceExistsError:
            pass
        hub = Hub(container)
        with TemporaryDirectory() as tmp:
            folder = Path(tmp)
            file = folder / ("sensor 1+ " + uuid.uuid4().hex + ".bin")
            file.write_bytes(bytes(range(256)) * 31)
            ctx, ca = tls_context(folder)
            private_seen, public_seen = [], []
            with ingress(ctx, True, private_seen) as gateway, ingress(ctx, False, public_seen) as public:
                def client(url, endpoint=gateway):
                    parsed = urlsplit(url)
                    self.assertEqual(parsed.hostname, GATEWAY)
                    return BlobClient.from_blob_url(endpoint + parsed.path + "?" + parsed.query, connection_verify=ca, retry_total=0)

                correlation = upload(hub, file, GATEWAY, HOST, client)
                grant = hub.grants[correlation]
                self.assertEqual(private_seen[0].split("?", 1)[1], grant["sasToken"][1:])
                self.assertEqual(unquote(private_seen[0].split("?", 1)[0]), "/uploads/" + grant["blobName"])
                self.assertEqual(container.download_blob(grant["blobName"]).readall(), file.read_bytes())
                self.addCleanup(container.delete_blob, grant["blobName"])
                self.assertEqual(hub.status[0], (correlation, True, 200))
                self.assertEqual(hub.notifications, [{"deviceId": "meter-01", "blobName": grant["blobName"], "blobSizeInBytes": file.stat().st_size}])
                with self.assertRaises(HttpResponseError) as rejection:
                    with BlobClient.from_blob_url(public + private_seen[0], connection_verify=ca, retry_total=0) as blob:
                        blob.upload_blob(b"blocked", overwrite=True)
                self.assertEqual(rejection.exception.status_code, 403)
                self.assertEqual(private_seen, public_seen)
                with self.assertRaises(HttpResponseError):
                    upload(hub, file, GATEWAY, HOST, lambda url: client(url, public))
                self.assertEqual(hub.status[-1][1:], (False, 500))
                hub.twin["desired"]["uploadGatewayHost"] = "untrusted.example.net"
                with self.assertRaises(ValueError):
                    upload(hub, file, GATEWAY, HOST, client)
                self.assertEqual(len(private_seen), 1)
                self.assertEqual(len(hub.notifications), 1)


if __name__ == "__main__":
    unittest.main()
