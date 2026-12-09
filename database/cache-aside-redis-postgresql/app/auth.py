"""Validate single-tenant v2 access tokens and the assigned API role."""
from functools import lru_cache
import os
import jwt
from flask import abort, request


@lru_cache
def jwks():
    tenant = os.environ["TENANT_ID"]
    return jwt.PyJWKClient(f"https://login.microsoftonline.com/{tenant}/discovery/v2.0/keys", timeout=3)


def caller():
    scheme, _, token = request.headers.get("Authorization", "").partition(" ")
    if scheme.lower() != "bearer" or not token:
        abort(401)
    try:
        claims = jwt.decode(token, jwks().get_signing_key_from_jwt(token).key, algorithms=["RS256"],
                            audience=os.environ["API_AUDIENCE"],
                            issuer=f"https://login.microsoftonline.com/{os.environ['TENANT_ID']}/v2.0",
                            options={"require": ["exp", "oid", "tid"]})
    except jwt.PyJWKClientConnectionError:
        abort(503)
    except jwt.PyJWTError:
        abort(401)
    if claims["tid"] != os.environ["TENANT_ID"]:
        abort(401)
    if "Cache.Items.ReadWrite" not in claims.get("roles", []):
        abort(403)
    return claims["tid"] + ":" + claims["oid"]
