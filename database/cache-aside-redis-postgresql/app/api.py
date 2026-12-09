"""Single-tenant, per-principal catalog API for App Service."""
import logging
import os
import re

from flask import Flask, abort, jsonify, request

from auth import caller
from services import cache, database
from workflow import Busy, Catalog, DB_ERRORS

logging.basicConfig(level=logging.INFO)
app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 16384
catalog = Catalog(database, cache, ttl=int(os.getenv("CACHE_TTL", "60")))


@app.route("/items/<item>", methods=["GET", "PUT", "DELETE"])
def items(item):
    owner = caller()
    if not re.fullmatch(r"[a-zA-Z0-9_-]{1,100}", item):
        abort(400)
    try:
        if request.method == "GET":
            value = catalog.read(owner, item)
            if value is None:
                abort(404)
            return jsonify(value=value)
        value = None
        if request.method == "PUT":
            body = request.get_json()
            if not isinstance(body, dict) or not isinstance(body.get("value"), str):
                abort(400)
            value = body["value"]
            if len(value) > 2048 or "\0" in value:
                abort(400)
        catalog.write(owner, item, value)
        return "", 204
    except (Busy, *DB_ERRORS):
        abort(503)
