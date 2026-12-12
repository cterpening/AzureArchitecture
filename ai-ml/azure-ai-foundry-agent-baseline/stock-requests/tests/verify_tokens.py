"""Exercise the production token verifier with a local RSA signing key."""

import sys
from pathlib import Path
from time import time
from unittest.mock import patch
from uuid import uuid4

from cryptography.hazmat.primitives.asymmetric import rsa
from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient
import jwt

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from runtime import validate_token


def main():
    tenant, audience = str(uuid4()), str(uuid4())
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    jwk = jwt.algorithms.RSAAlgorithm.to_jwk(key.public_key(), as_dict=True)
    now = int(time())
    claims = {
        "iss": f"https://login.microsoftonline.com/{tenant}/v2.0",
        "tid": tenant,
        "aud": audience,
        "iat": now - 120,
        "exp": now + 120,
        "oid": str(uuid4()),
    }
    app = FastAPI()

    @app.get("/")
    def identity(token=Depends(validate_token(tenant, audience))):
        return token["oid"]

    client = TestClient(app)
    with patch.object(
        jwt.PyJWKClient,
        "fetch_data",
        return_value={"keys": [dict(jwk, kid="pilot", use="sig", alg="RS256")]},
    ):
        for edits, expected in (
            ({}, 200),
            ({"aud": str(uuid4())}, 401),
            ({"tid": str(uuid4())}, 401),
            ({"iss": "https://issuer.invalid/"}, 401),
            ({"exp": now - 60}, 401),
        ):
            token = jwt.encode(
                {**claims, **edits}, key, algorithm="RS256", headers={"kid": "pilot"}
            )
            response = client.get("/", headers={"Authorization": "Bearer " + token})
            assert response.status_code == expected, response.text
            if expected == 200:
                assert response.json() == claims["oid"]
    print("Verified RSA signature, tenant, issuer, expiry and API audience.")


if __name__ == "__main__":
    main()
