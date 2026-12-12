"""Verify a private S/4HANA Business Partner read using the tenant's normal SAP Gateway identity."""

import argparse
from http.client import HTTPSConnection
import json
import os
import re
import ssl
from urllib.parse import urlencode, urlsplit


def get_entity(origin, path, ca, token):
    url = urlsplit(origin)
    if (
        url.scheme != "https"
        or not url.hostname
        or url.username
        or url.password
        or url.path not in ("", "/")
        or url.query
        or url.fragment
    ):
        raise ValueError(
            "Provide the private SAP HTTPS origin without credentials or a path."
        )
    if not token:
        raise ValueError(
            "Set SAP_ACCESS_TOKEN to the short-lived read-only service credential."
        )
    client = HTTPSConnection(
        url.hostname,
        url.port,
        context=ssl.create_default_context(cafile=ca),
        timeout=15,
    )
    try:
        client.request(
            "GET",
            path,
            headers={"Accept": "application/json", "Authorization": "Bearer " + token},
        )
        response = client.getresponse()
        if response.status != 200:
            raise ValueError(f"SAP Gateway returned HTTP {response.status}.")
        body = response.read(1_048_577)
        if len(body) > 1_048_576:
            raise ValueError("The SAP result exceeded the expected test result size.")
        return json.loads(body)["d"]
    finally:
        client.close()


def business_partner(origin, ca, token, partner):
    if not re.fullmatch(r"[0-9A-Za-z]{1,10}", partner):
        raise ValueError(
            "Supply an approved SAP test partner key of at most ten alphanumeric characters."
        )
    path = f"/sap/opu/odata/SAP/API_BUSINESS_PARTNER/A_BusinessPartner(BusinessPartner='{partner}')?"
    result = get_entity(
        origin,
        path + urlencode({"$select": "BusinessPartner", "$format": "json"}),
        ca,
        token,
    )
    if result.get("BusinessPartner") != partner:
        raise ValueError("The returned partner differs from the test record.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--origin", required=True)
    parser.add_argument(
        "--ca", help="Private CA PEM bundle. Defaults to the system trust store."
    )
    parser.add_argument("--partner", required=True)
    args = parser.parse_args()
    business_partner(args.origin, args.ca, os.getenv("SAP_ACCESS_TOKEN"), args.partner)
    print(
        "The authenticated S/4HANA Business Partner read matched the configured test key."
    )
