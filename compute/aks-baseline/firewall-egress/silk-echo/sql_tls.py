"""Verify the SQL peer's SAN with current PyOpenSSL certificates and python-tds 1.17.1."""
from ipaddress import ip_address

import pytds
import pytds.tls
from service_identity.cryptography import verify_certificate_hostname, verify_certificate_ip_address
from service_identity.exceptions import CertificateError, VerificationError


def verified_name(cert, name):
    name = name.decode("ascii")
    leaf = cert.to_cryptography()
    try:
        try:
            ip_address(name)
        except ValueError:
            verify_certificate_hostname(leaf, name)
        else:
            verify_certificate_ip_address(leaf, name)
    except (CertificateError, VerificationError):
        return False
    return True


# The driver's built-in SAN lookup uses X509.get_extension, removed in PyOpenSSL 25.
# Keep its TLS chain verification intact and replace only the peer-name comparison.
pytds.tls.validate_host = verified_name


def connect(**kwargs):
    return pytds.connect(validate_host=True, **kwargs)
