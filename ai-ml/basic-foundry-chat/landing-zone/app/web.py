"""Private App Service client for the published Foundry Agent Application."""
import os
from urllib.parse import urlsplit
import re

from azure.core.exceptions import ClientAuthenticationError, ServiceRequestError
from azure.identity import ManagedIdentityCredential
from flask import Flask, jsonify, render_template, request
import requests


class PublishedAgent:
    def __init__(self, endpoint, credential, session=None):
        url = urlsplit(endpoint)
        if (url.scheme != "https" or url.username or url.password or url.query or url.fragment or
                not re.fullmatch(r"[a-z0-9-]+\.services\.ai\.azure\.com", url.hostname or "") or
                not re.fullmatch(r"/api/projects/[\w-]+/applications/[\w-]+/protocols/openai", url.path)):
            raise ValueError("Use the published Agent Application's HTTPS Responses endpoint")
        self.endpoint = endpoint + "/responses"
        self.credential = credential
        self.session = session or requests.Session()

    def answer(self, question):
        token = self.credential.get_token("https://ai.azure.com/.default")
        result = self.session.post(self.endpoint, params={"api-version": "2025-11-15-preview"},
                                   headers={"Authorization": "Bearer " + token.token},
                                   json={"input": question}, timeout=(5, 60), allow_redirects=False)
        if result.status_code in (401, 403):
            return None, result.status_code
        if result.status_code != 200:
            return None, 502
        texts = [part["text"] for item in result.json().get("output", []) if item.get("type") == "message"
                 for part in item.get("content", []) if part.get("type") == "output_text" and isinstance(part.get("text"), str)]
        return ("\n".join(texts), 200) if texts else (None, 502)


def create_app(agent=None):
    if agent is None:
        agent = PublishedAgent(os.environ["FOUNDRY_APPLICATION"],
                               ManagedIdentityCredential(client_id=os.environ["AZURE_CLIENT_ID"]))
    app = Flask(__name__)
    app.config["MAX_CONTENT_LENGTH"] = 16384

    @app.before_request
    def authenticate():
        # App Service Easy Auth supplies this header after authenticating the caller.
        if not request.headers.get("X-MS-CLIENT-PRINCIPAL-ID"):
            return jsonify(error="Sign in to the chat application."), 401

    @app.get("/")
    def index():
        return render_template("chat.html")

    @app.post("/api/chat")
    def chat():
        body = request.get_json(silent=True)
        question = body.get("question") if isinstance(body, dict) else None
        if not isinstance(question, str) or not question.strip() or len(question) > 4000:
            return jsonify(error="Enter a question of 1–4,000 characters."), 400
        try:
            text, status = agent.answer(question.strip())
        except (ClientAuthenticationError, ServiceRequestError):
            return jsonify(error="The workload identity is unavailable."), 503
        except (requests.RequestException, ValueError):
            return jsonify(error="The agent endpoint is unavailable."), 502
        if status in (401, 403):
            return jsonify(error="The chat workload could not authenticate to the agent." if status == 401
                           else "This chat workload has no access to the published agent."), status
        if status != 200:
            return jsonify(error="The agent could not complete the request."), status
        return jsonify(answer=text)

    return app
