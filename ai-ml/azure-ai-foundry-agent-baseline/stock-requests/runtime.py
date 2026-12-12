"""Construct production clients for a private Foundry model, Cosmos DB and the stockroom."""

import os
from uuid import UUID

from azure.cosmos import CosmosClient
from azure.identity import ManagedIdentityCredential, get_bearer_token_provider
from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
import httpx
import jwt

from service import stockroom_app, workflow_app
from specialists import Specialists


def validate_token(tenant, audience):
    issuer = "https://login.microsoftonline.com/" + str(UUID(tenant)) + "/v2.0"
    keys = jwt.PyJWKClient(
        "https://login.microsoftonline.com/" + tenant + "/discovery/v2.0/keys"
    )
    bearer = HTTPBearer()

    def authenticate(header: HTTPAuthorizationCredentials = Depends(bearer)):
        try:
            key = keys.get_signing_key_from_jwt(header.credentials).key
            claims = jwt.decode(
                header.credentials,
                key,
                algorithms=["RS256"],
                audience=audience,
                issuer=issuer,
                options={"require": ["exp", "iat", "aud", "iss", "tid", "oid"]},
            )
            if claims["tid"] != tenant:
                raise ValueError("Unexpected tenant.")
            return claims
        except (ValueError, jwt.PyJWTError) as error:
            raise HTTPException(401, "Invalid access token.") from error

    return authenticate


def create_app():
    env = os.environ
    credential = ManagedIdentityCredential(client_id=env["AZURE_CLIENT_ID"])
    cosmos = CosmosClient(env["COSMOS_ENDPOINT"], credential=credential)
    container = cosmos.get_database_client(env["COSMOS_DATABASE"]).get_container_client(
        env["COSMOS_CONTAINER"]
    )
    authenticate = validate_token(env["TENANT_ID"], env["AUDIENCE"])
    if env["SERVICE"] == "stockroom":
        return stockroom_app(container, env["COORDINATOR_PRINCIPAL_ID"], authenticate)
    if env["SERVICE"] != "workflow":
        raise ValueError("Unknown pilot service.")
    from agent_framework.openai import OpenAIChatClient

    token = get_bearer_token_provider(
        credential, "https://cognitiveservices.azure.com/.default"
    )
    client = OpenAIChatClient(
        model=env["MODEL_DEPLOYMENT"], base_url=env["MODEL_BASE_URL"], api_key=token
    )

    def send_order(order):
        token = credential.get_token(env["STOCKROOM_SCOPE"]).token
        response = httpx.post(
            env["STOCKROOM_URL"] + "/orders",
            json=order,
            timeout=15,
            headers={"Authorization": "Bearer " + token},
        )
        response.raise_for_status()
        return response.json()

    return workflow_app(container, Specialists(client), send_order, authenticate)
