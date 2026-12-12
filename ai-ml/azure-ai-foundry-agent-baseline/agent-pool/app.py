"""Private HTTP entrypoint for the AKS-hosted agent factory."""

import json
import os
from pathlib import Path
from uuid import UUID

from azure.cosmos import CosmosClient
from azure.identity import WorkloadIdentityCredential
from fastapi import Depends, FastAPI, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
import jwt
from pydantic import BaseModel, Field

from cloud import Conversation, Foundry, Search, edition, endpoint
from router import NoMatch, Router, Unavailable, registry


class Turn(BaseModel):
    conversation: UUID
    capability: str = Field(pattern="^[a-z][a-z0-9-]{1,62}$")
    query: str = Field(min_length=1, max_length=2000)


def create_api(router, verify):
    app = FastAPI(docs_url=None, redoc_url=None)

    @app.get("/health")
    def health():
        return {"ready": True}

    @app.post("/turn")
    def turn(body: Turn, claims=Depends(verify)):
        if "Pool." + body.capability not in claims.get("roles", []):
            raise HTTPException(403, "Missing capability role.")
        try:
            return router.answer(
                claims["oid"], str(body.conversation), body.capability, body.query
            )
        except NoMatch as error:
            raise HTTPException(422, str(error)) from error
        except Unavailable as error:
            raise HTTPException(503, str(error)) from error

    return app


def create_app():
    env = os.environ
    tenant = str(UUID(env["AZURE_TENANT_ID"]))
    audience = str(UUID(env["AUDIENCE"]))
    issuer = "https://login.microsoftonline.com/" + tenant + "/v2.0"
    jwks = jwt.PyJWKClient(
        "https://login.microsoftonline.com/" + tenant + "/discovery/v2.0/keys"
    )
    bearer = HTTPBearer()

    def verify(header: HTTPAuthorizationCredentials = Depends(bearer)):
        try:
            key = jwks.get_signing_key_from_jwt(header.credentials).key
            claims = jwt.decode(
                header.credentials,
                key,
                algorithms=["RS256"],
                issuer=issuer,
                audience=audience,
                options={"require": ["exp", "iat", "tid", "oid", "aud", "iss"]},
            )
            if claims["tid"] != tenant:
                raise ValueError("Unexpected tenant.")
            return claims
        except (ValueError, jwt.PyJWTError) as error:
            raise HTTPException(401, "Invalid access token.") from error

    cred = WorkloadIdentityCredential()
    agents = registry(json.loads(Path(__file__).with_name("agents.json").read_text()))
    model = Foundry(
        cred,
        env["OPENAI_NAME"],
        env["EMBEDDING"],
        env["SELECTOR"],
        int(env["DIMENSIONS"]),
    )
    lookup = Search(cred, env["SEARCH_NAME"], env["SEARCH_INDEX"], edition(agents))
    container = (
        CosmosClient(
            endpoint(env["COSMOS_NAME"], "documents.azure.com"), credential=cred
        )
        .get_database_client(env["DATABASE"])
        .get_container_client("conversations")
    )
    return create_api(Router(agents, lookup, model, Conversation(container)), verify)
