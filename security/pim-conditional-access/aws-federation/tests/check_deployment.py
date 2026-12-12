"""Verify the Graph assignment, commercial AWS trust and metadata rollover prerequisites."""

import argparse
import base64
from datetime import datetime, timedelta, timezone
import json
from pathlib import Path
import subprocess
import sys

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.x509.oid import NameOID

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from prepare_stack import render


def run(cli):
    arm = json.loads(
        subprocess.check_output(
            [cli, "build", str(ROOT / "bicep/main.bicep"), "--stdout"], text=True
        )
    )
    assert arm["imports"]["microsoftGraphV1"]["version"] == "1.0.0"
    sp, assignment = arm["resources"]["enterprise"], arm["resources"]["pilot"]
    assert (
        sp["existing"] and sp["properties"]["appId"] == "[parameters('applicationId')]"
    )
    props = assignment["properties"]
    assert (
        assignment["type"] == "Microsoft.Graph/appRoleAssignedTo@v1.0"
        and props["principalId"] == "[parameters('assignedUserId')]"
    )
    assert all(
        key in props["appRoleId"]
        for key in (
            "appRoleAssignmentRequired",
            "preferredSingleSignOnMode",
            "allowedMemberTypes",
            "isEnabled",
            "excludedUserId",
            "fail(",
        )
    )
    tenant = "00000000-0000-0000-0000-000000000001"
    now = datetime.now(timezone.utc)
    name = x509.Name(
        [x509.NameAttribute(NameOID.COMMON_NAME, "Local metadata fixture")]
    )
    key = ec.generate_private_key(ec.SECP256R1())
    cert = (
        x509.CertificateBuilder()
        .subject_name(name)
        .issuer_name(name)
        .public_key(key.public_key())
        .serial_number(1)
        .not_valid_before(now - timedelta(days=1))
        .not_valid_after(now + timedelta(days=1))
        .sign(key, hashes.SHA256())
    )
    der = base64.b64encode(cert.public_bytes(serialization.Encoding.DER)).decode()
    xml = f'<EntityDescriptor xmlns="urn:oasis:names:tc:SAML:2.0:metadata" entityID="https://sts.windows.net/{tenant}/"><IDPSSODescriptor><KeyDescriptor use="signing"><X509Certificate xmlns="http://www.w3.org/2000/09/xmldsig#">{der}</X509Certificate></KeyDescriptor><SingleSignOnService Location="https://login.microsoftonline.com/{tenant}/saml2"/></IDPSSODescriptor></EntityDescriptor>'
    out = render(xml, tenant, now)["Resources"]
    assert out["Provider"]["Properties"]["SamlMetadataDocument"] == xml
    role = out["PilotRole"]["Properties"]
    assert (
        role["RoleName"] == "EntraFederationWitness"
        and "Policies" not in role
        and "ManagedPolicyArns" not in role
    )
    (trust,) = role["AssumeRolePolicyDocument"]["Statement"]
    assert trust == {
        "Action": "sts:AssumeRoleWithSAML",
        "Effect": "Allow",
        "Principal": {"Federated": {"Ref": "Provider"}},
        "Condition": {
            "StringEquals": {"SAML:aud": "https://signin.aws.amazon.com/saml"}
        },
    }
    for altered, t in [
        (xml.replace("sts.windows.net", "unrelated.test"), now),
        (xml.replace("login.microsoftonline.com", "unrelated.test"), now),
        (xml, now + timedelta(days=2)),
    ]:
        try:
            render(altered, tenant, t)
        except ValueError:
            continue
        raise AssertionError("Invalid metadata accepted.")
    print(
        "Verified the Graph assignment and scoped IAM trust, including metadata issuer, endpoint and certificate validity."
    )


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--bicep", default="bicep")
    run(p.parse_args().bicep)
