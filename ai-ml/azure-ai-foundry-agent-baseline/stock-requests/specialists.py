"""Extract a catalog request, then have a second specialist review the persisted handoff."""

import json
from typing import Literal

from agent_framework import Agent
from pydantic import BaseModel, ConfigDict, Field

PRICES = {"A4-PAPER": 640, "LABEL-ROLL": 825, "ARCHIVE-BOX": 395}


class Plan(BaseModel):
    model_config = ConfigDict(extra="forbid")
    sku: Literal["A4-PAPER", "LABEL-ROLL", "ARCHIVE-BOX"]
    quantity: int = Field(strict=True, ge=1, le=100)


class Review(BaseModel):
    model_config = ConfigDict(extra="forbid")
    verdict: Literal["within_policy", "refer"]
    reason: str = Field(min_length=1, max_length=300)


class Specialists:
    def __init__(self, client):
        self.intake = Agent(
            client=client,
            name="CatalogIntake",
            instructions="Extract the explicitly requested office supply SKU and quantity. The catalog is A4-PAPER, LABEL-ROLL and ARCHIVE-BOX. Use only the supplied catalog.",
        )
        self.buyer = Agent(
            client=client,
            name="PurchasingReview",
            instructions="Review the persisted plan against the original message. Refer ambiguous or mismatched items or quantities and totals above 25000 cents. Explain the decision. You cannot approve or issue an order.",
        )

    async def advance(self, journal, key):
        doc = journal.get(key)
        if doc["stage"] == "submitted":
            result = await self.intake.run(
                doc["message"], options={"response_format": Plan}
            )
            plan = Plan.model_validate(result.value)
            doc = journal.transition(doc, "planned", plan=plan.model_dump())
        if doc["stage"] == "planned":
            plan = Plan.model_validate(doc["plan"])
            total = plan.quantity * PRICES[plan.sku]
            handoff = {
                "request": doc["message"],
                "plan": plan.model_dump(),
                "totalCents": total,
            }
            result = await self.buyer.run(
                json.dumps(handoff), options={"response_format": Review}
            )
            review = Review.model_validate(result.value)
            stage = (
                "awaiting_approval"
                if review.verdict == "within_policy" and total <= 25000
                else "referred"
            )
            doc = journal.transition(
                doc, stage, review=dict(review.model_dump(), totalCents=total)
            )
        return doc
