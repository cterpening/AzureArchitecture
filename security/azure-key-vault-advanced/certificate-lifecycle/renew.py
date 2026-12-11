"""Reconcile one allowlisted TLS certificate with Key Vault and a nonintegrated Windows CA."""
import base64
from datetime import datetime, timedelta, timezone
import json
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

import requests
from cryptography import x509
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat, pkcs7
from cryptography.x509.verification import PolicyBuilder, Store

API = "2025-07-01"


def decode(value):
    return base64.urlsafe_b64decode(value + "=" * (-len(value) % 4))


def public_key(item):
    return item.public_key().public_bytes(Encoding.DER, PublicFormat.SubjectPublicKeyInfo)


def dns_names(item):
    return item.extensions.get_extension_for_class(x509.SubjectAlternativeName).value.get_values_for_type(x509.DNSName)


class Vault:
    def __init__(self, uri, name, token):
        self.path = uri.rstrip("/") + "/certificates/" + name
        self.headers = {"Authorization": "Bearer " + token}

    def request(self, method, suffix="", body=None, missing_ok=False):
        response = requests.request(method, self.path + suffix, params={"api-version": API}, json=body,
                                    headers=self.headers, allow_redirects=False, timeout=30)
        if missing_ok and response.status_code == 404:
            return None
        response.raise_for_status()
        return response.json()


class WindowsCA:
    def __init__(self, authority, template):
        self.authority = authority
        self.template = template

    def issue(self, csr):
        with TemporaryDirectory() as folder:
            directory = Path(folder)
            request = directory / "request.req"
            request.write_bytes(csr.public_bytes(Encoding.PEM))
            result = subprocess.run(["certreq.exe", "-q", "-binary", "-submit", "-config", self.authority,
                                     "-attrib", "CertificateTemplate:" + self.template, str(request),
                                     str(directory / "issued.cer"), str(directory / "chain.p7b")],
                                    capture_output=True, timeout=120)
            leaf = directory / "issued.cer"
            if result.returncode or not leaf.exists():
                raise RuntimeError("AD CS did not return an issued certificate. Inspect the CA request disposition.")
            issued = x509.load_der_x509_certificate(leaf.read_bytes())
            chain = pkcs7.load_der_pkcs7_certificates((directory / "chain.p7b").read_bytes())
            return issued, [c for c in chain if c != issued]


def new_policy(dns):
    return {"issuer": {"name": "Unknown"}, "key_props": {"exportable": True, "kty": "RSA", "key_size": 2048, "reuse_key": False},
            "secret_props": {"contentType": "application/x-pkcs12"},
            "x509_props": {"subject": "CN=" + dns, "sans": {"dns_names": [dns]}, "ekus": ["1.3.6.1.5.5.7.3.1"],
                           "key_usage": ["digitalSignature", "keyEncipherment"], "validity_months": 12}}


def reconcile(vault, issuer, dns, renew_days, anchor, now=None):
    now = now or datetime.now(timezone.utc)
    if not re.fullmatch(r"(?=.{1,253}$)([a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9-]+", dns) or not 1 <= renew_days <= 90:
        raise ValueError("Provide an exact DNS name and renewal window from 1 to 90 days")
    current = vault.request("GET", missing_ok=True)
    if current:
        if not current.get("attributes", {}).get("enabled", True):
            raise ValueError("Existing certificate is disabled. Inspect the vault policy.")
        certificate = x509.load_der_x509_certificate(decode(current["cer"]))
        if current["policy"]["issuer"]["name"].lower() != "unknown" or dns_names(certificate) != [dns]:
            raise ValueError("Existing certificate has a different issuer policy or DNS identity")
        if certificate.not_valid_after_utc > now + timedelta(days=renew_days):
            return {"state": "current", "certificateId": current["id"], "secretId": current["sid"]}
    pending = vault.request("GET", "/pending", missing_ok=True)
    if not pending or pending["status"].lower() == "completed":
        # Omitting policy on renewal preserves the existing key, issuer and secret policy.
        pending = vault.request("POST", "/create", {} if current else {"policy": new_policy(dns)})
    if pending["status"].lower() != "inprogress" or pending.get("issuer", {}).get("name", "").lower() != "unknown":
        raise ValueError("Key Vault pending operation requires operator inspection")
    csr = x509.load_der_x509_csr(decode(pending["csr"]))
    if not csr.is_signature_valid or dns_names(csr) != [dns]:
        raise ValueError("Pending request does not match the configured DNS identity")
    leaf, others = issuer.issue(csr)
    if public_key(csr) != public_key(leaf) or dns_names(leaf) != [dns]:
        raise ValueError("Issued certificate does not match the Key Vault CSR")
    verifier = PolicyBuilder().store(Store([anchor])).time(now).build_server_verifier(x509.DNSName(dns))
    verified = verifier.verify(leaf, [c for c in others if c != anchor])
    if leaf.not_valid_after_utc <= now + timedelta(days=renew_days):
        raise ValueError("Issued lifetime must extend beyond the next renewal window")
    chain = [base64.b64encode(c.public_bytes(Encoding.DER)).decode("ascii") for c in verified[:-1]]
    try:
        published = vault.request("POST", "/pending/merge", {"x5c": chain})
    except requests.HTTPError as error:
        if error.response.status_code not in {404, 409}:
            raise
        # Another worker may have completed this same pending operation.
        published = vault.request("GET")
        if current and published["id"] == current["id"]:
            raise
    if decode(published["cer"]) != leaf.public_bytes(Encoding.DER):
        raise ValueError("Published leaf differs from the verified CA response. Recheck the active version.")
    return {"state": "published", "certificateId": published["id"], "secretId": published["sid"],
            "consumerSecretUri": published["sid"].rsplit("/", 1)[0]}


def main():
    cfg = json.loads(base64.b64decode(os.environ["CERTLC_CONFIGURATION"]))
    anchor = x509.load_pem_x509_certificate(Path(cfg["trustedRootPem"]).read_bytes())
    vault = Vault(cfg["vaultUri"], cfg["certificateName"], os.environ["CERTLC_TOKEN"])
    result = reconcile(vault, WindowsCA(cfg["authority"], cfg["template"]), cfg["dnsName"], cfg["renewDays"], anchor)
    print(json.dumps(result))


if __name__ == "__main__":
    main()
