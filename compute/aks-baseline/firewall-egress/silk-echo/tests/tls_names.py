"""Check the SQL driver's hostname callback for DNS SANs and IP SANs."""
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

from OpenSSL import crypto

from sql_lab import certificates
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sql_tls import verified_name

with TemporaryDirectory() as directory:
    certificates(Path(directory))
    cert = crypto.load_certificate(crypto.FILETYPE_PEM, Path(directory, "server.pem").read_bytes())
    assert verified_name(cert=cert, name=b"clone.silk.svc.cluster.local")
    assert verified_name(cert=cert, name=b"127.0.0.1")
    assert not verified_name(cert=cert, name=b"source.silk.svc.cluster.local")
    assert not verified_name(cert=cert, name=b"127.0.0.2")
    print("SQL TLS verifies DNS and IP subject alternative names and rejects unrelated peers.")
