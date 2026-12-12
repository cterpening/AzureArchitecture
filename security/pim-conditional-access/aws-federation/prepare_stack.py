"""Build the AWS pilot stack from the dedicated Entra application's published metadata."""

import argparse
from datetime import datetime, timezone
import base64
import json
from pathlib import Path
from uuid import UUID

from cryptography import x509
from defusedxml.ElementTree import fromstring

MD = "{urn:oasis:names:tc:SAML:2.0:metadata}"
DS = "{http://www.w3.org/2000/09/xmldsig#}"


def render(xml, tenant, now):
    tenant = str(UUID(tenant))
    if len(xml) > 500_000:
        raise ValueError("Metadata exceeds the pilot stack size limit.")
    descriptor = fromstring(xml)
    if (
        descriptor.tag != MD + "EntityDescriptor"
        or descriptor.get("entityID", "").lower()
        != "https://sts.windows.net/" + tenant + "/"
    ):
        raise ValueError("Wrong Entra metadata entity.")
    idp = descriptor.find(MD + "IDPSSODescriptor")
    endpoint = "https://login.microsoftonline.com/" + tenant + "/saml2"
    if idp is None or not any(
        s.get("Location", "").lower() == endpoint
        for s in idp.findall(MD + "SingleSignOnService")
    ):
        raise ValueError("The published tenant SAML sign-in endpoint is missing.")
    certs = []
    for key in idp.findall(MD + "KeyDescriptor"):
        if key.get("use", "signing") == "signing":
            for node in key.findall(".//" + DS + "X509Certificate"):
                certs.append(
                    x509.load_der_x509_certificate(
                        base64.b64decode(
                            "".join((node.text or "").split()), validate=True
                        )
                    )
                )
    if not any(c.not_valid_before_utc <= now < c.not_valid_after_utc for c in certs):
        raise ValueError("No currently valid Entra signing certificate.")
    stack = json.loads(Path(__file__).with_name("aws-stack.json").read_text())
    del stack["Parameters"]
    stack["Resources"]["Provider"]["Properties"]["SamlMetadataDocument"] = xml
    return stack


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("metadata", type=Path)
    p.add_argument("--tenant", required=True)
    args = p.parse_args()
    print(
        json.dumps(
            render(
                args.metadata.read_text(encoding="utf-8-sig"),
                args.tenant,
                datetime.now(timezone.utc),
            ),
            indent=2,
        )
    )
