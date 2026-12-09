from functools import cache
import os
from uuid import UUID

import jwt


class Denied(Exception):
    def __init__(self, status):
        self.status = status


@cache
def keyset(tenant):
    return jwt.PyJWKClient(f"https://login.microsoftonline.com/{tenant}/discovery/v2.0/keys", timeout=3)


def caller(header):
    scheme, _, token = (header or "").partition(" ")
    if scheme.lower() != "bearer" or not token:
        raise Denied(401)
    tenant = os.environ["TENANT_ID"]
    try:
        principal = jwt.decode(token, keyset(tenant).get_signing_key_from_jwt(token).key, algorithms=["RS256"],
                               audience=os.environ["API_AUDIENCE"], issuer=f"https://login.microsoftonline.com/{tenant}/v2.0",
                               options={"require": ["exp", "tid", "oid"]})
        owner = str(UUID(principal["oid"]))
    except jwt.PyJWKClientConnectionError as exc:
        raise Denied(503) from exc
    except (jwt.PyJWTError, ValueError, TypeError, AttributeError) as exc:
        raise Denied(401) from exc
    roles = principal.get("roles", [])
    if principal["tid"] != tenant or not isinstance(roles, list) or "Cache.Items.ReadWrite" not in roles:
        raise Denied(403)
    return tenant + ":" + owner
