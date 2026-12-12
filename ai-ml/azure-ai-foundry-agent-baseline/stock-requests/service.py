"""Internal Container Apps endpoints for requests, approvals and stockroom receipts."""

from uuid import UUID

import httpx
from agent_framework.exceptions import ChatClientException
from azure.cosmos import exceptions
from fastapi import Depends, FastAPI, HTTPException
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict, Field
from typing import Literal

from journal import Conflict, Journal, accept_order, public


class Submission(BaseModel):
    message: str = Field(min_length=3, max_length=2000)


class Decision(BaseModel):
    decision: Literal["approve", "deny"]


class Order(BaseModel):
    model_config = ConfigDict(extra="forbid")
    id: UUID
    sku: Literal["A4-PAPER", "LABEL-ROLL", "ARCHIVE-BOX"]
    quantity: int = Field(strict=True, ge=1, le=100)
    totalCents: int = Field(strict=True, gt=0, le=25000)


def base_app():
    app = FastAPI(docs_url=None, redoc_url=None)

    @app.get("/health")
    def health():
        return {"ready": True}

    @app.exception_handler(Conflict)
    async def conflict(request, error):
        return JSONResponse({"detail": str(error)}, 409)

    @app.exception_handler(PermissionError)
    async def denied(request, error):
        return JSONResponse({"detail": str(error)}, 403)

    @app.exception_handler(exceptions.CosmosResourceNotFoundError)
    async def missing(request, error):
        return JSONResponse({"detail": "Unknown request."}, 404)

    @app.exception_handler(ChatClientException)
    @app.exception_handler(httpx.HTTPError)
    async def upstream(request, error):
        return JSONResponse(
            {"detail": "Upstream unavailable. Retry the same request ID."}, 503
        )

    return app


def require_role(claims, name):
    if name not in claims.get("roles", []):
        raise HTTPException(403, "Missing application role.")


def workflow_app(container, specialists, send_order, authenticate):
    def delegated(claims=Depends(authenticate)):
        if "Orders.Access" not in claims.get("scp", "").split():
            raise PermissionError("A delegated workflow token is required.")
        return claims

    journal = Journal(container)
    app = base_app()

    @app.post("/requests/{key}")
    def submit(key: UUID, body: Submission, claims=Depends(delegated)):
        require_role(claims, "Orders.Submit")
        return public(journal.submit(str(key), claims["oid"], body.message))

    @app.post("/requests/{key}/review")
    async def analyze(key: UUID, claims=Depends(delegated)):
        require_role(claims, "Orders.Submit")
        if journal.get(str(key))["requester"] != claims["oid"]:
            raise PermissionError("Only the submitting identity can start this review.")
        return public(await specialists.advance(journal, str(key)))

    @app.get("/requests/{key}")
    def status(key: UUID, claims=Depends(delegated)):
        doc = journal.get(str(key))
        if doc["requester"] != claims["oid"]:
            require_role(claims, "Orders.Approve")
        return public(doc)

    @app.post("/requests/{key}/decision")
    def decide(key: UUID, body: Decision, claims=Depends(delegated)):
        require_role(claims, "Orders.Approve")
        return public(journal.decide(str(key), claims["oid"], body.decision))

    @app.post("/requests/{key}/dispatch")
    def dispatch(key: UUID, claims=Depends(delegated)):
        require_role(claims, "Orders.Approve")
        return public(journal.issue(str(key), send_order))

    return app


def stockroom_app(container, coordinator_id, authenticate):
    app = base_app()

    @app.post("/orders")
    def reserve(order: Order, claims=Depends(authenticate)):
        require_role(claims, "Orders.Issue")
        if claims["oid"] != coordinator_id:
            raise PermissionError("Only the coordinator identity can issue orders.")
        return accept_order(container, order.model_dump(mode="json"))

    return app
