"""Single-instance chat UI behind App Service's single-tenant Easy Auth."""
from functools import lru_cache
import hmac
import os
import secrets

from azure.ai.projects import AIProjectClient
from azure.identity import DefaultAzureCredential
from flask import Flask, abort, render_template, request, session
from openai import APIError
from azure.core.exceptions import AzureError


@lru_cache(maxsize=1)
def client():
    project = AIProjectClient(endpoint=os.environ["FOUNDRY_PROJECT_ENDPOINT"], credential=DefaultAzureCredential(),
                              allow_preview=True)
    return project.get_openai_client(agent_name=os.environ["FOUNDRY_AGENT_NAME"], max_retries=0, timeout=90)


def create_app(get_client=client):
    app = Flask(__name__)
    app.config.update(SECRET_KEY=secrets.token_bytes(32), SESSION_COOKIE_SECURE=True,
                      SESSION_COOKIE_HTTPONLY=True, SESSION_COOKIE_SAMESITE="Lax", MAX_CONTENT_LENGTH=16384)

    @app.route("/", methods=["GET", "POST"])
    def chat():
        owner = request.headers.get("X-MS-CLIENT-PRINCIPAL-ID")
        if not owner:
            abort(401)
        if session.get("owner") != owner:
            session.clear()
            session.update(owner=owner, csrf=secrets.token_urlsafe(32))

        reply, status = "", 200
        if request.method == "POST":
            if not hmac.compare_digest(request.form.get("csrf", ""), session["csrf"]):
                abort(403)
            if request.form.get("action") == "reset":
                session.pop("conversation", None)
            else:
                question = request.form.get("question", "").strip()
                if not 1 <= len(question) <= 2000:
                    abort(400)
                try:
                    agent = get_client()
                    if "conversation" not in session:
                        session["conversation"] = agent.conversations.create().id
                    result = agent.responses.create(input=question, conversation=session["conversation"])
                    if result.status == "completed" and result.output_text.strip():
                        reply = result.output_text
                    else:
                        reply, status = "The agent returned an incomplete response.", 502
                except (APIError, AzureError):
                    reply, status = "The hosted agent is unavailable. Retry or start a new conversation.", 502
        return render_template("chat.html", reply=reply), status, {"Cache-Control": "no-store"}

    return app
