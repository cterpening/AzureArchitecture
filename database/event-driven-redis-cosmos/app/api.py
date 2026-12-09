"""App Service API. Entra application roles authorize access to each caller's items."""
import json
import logging
import os
import re
import time
from functools import lru_cache

import jwt
from azure.core import MatchConditions
from azure.cosmos.exceptions import (CosmosAccessConditionFailedError, CosmosHttpResponseError,
                                     CosmosResourceExistsError, CosmosResourceNotFoundError)
from flask import Flask, abort, jsonify, request
from redis.exceptions import RedisError

from cache import MAX_VERSION, apply, keys
from services import cache, database

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 32768
logging.basicConfig(level=logging.INFO)


@lru_cache
def jwks():
    tenant = os.environ["TENANT_ID"]
    return jwt.PyJWKClient(f"https://login.microsoftonline.com/{tenant}/discovery/v2.0/keys", timeout=3)


def caller():
    token = request.headers.get("Authorization", "").removeprefix("Bearer ")
    try:
        claims = jwt.decode(token, jwks().get_signing_key_from_jwt(token).key, algorithms=["RS256"],
                            audience=os.environ["API_AUDIENCE"],
                            issuer=f"https://login.microsoftonline.com/{os.environ['TENANT_ID']}/v2.0",
                            options={"require": ["exp", "oid", "tid"]})
    except jwt.PyJWKClientConnectionError:
        abort(503)
    except jwt.PyJWTError:
        abort(401)
    if "Cache.Items.ReadWrite" not in claims.get("roles", []):
        abort(403)
    return claims["tid"] + ":" + claims["oid"]


def committed_write(items, tenant, item_id, value, deleted):
    for _ in range(5):
        try:
            previous = items.read_item(item_id, partition_key=tenant)
        except CosmosResourceNotFoundError:
            previous = None
        version = previous["version"] + 1 if previous else 1
        if version > MAX_VERSION:
            raise OverflowError("Version exhausted")
        item = {"id": item_id, "tenantId": tenant, "isDeleted": deleted, "version": version}
        if not deleted:
            item["value"] = value
        try:
            if previous is None:
                return items.create_item(item)
            return items.replace_item(item_id, item, etag=previous["_etag"],
                                      match_condition=MatchConditions.IfNotModified)
        except (CosmosResourceExistsError, CosmosAccessConditionFailedError):
            continue
    return None


class CacheReader:
    """After a failed Redis operation, bypass the cache briefly in this worker."""
    def __init__(self, clock=time.monotonic):
        self.clock = clock
        self.retry_after = 0.0

    def read(self, items, cache_factory, tenant, item_id):
        available = self.clock() >= self.retry_after
        if available:
            try:
                raw = cache_factory().get(keys(tenant, item_id)[1])
                if raw is not None:
                    logging.info("cache_read=hit")
                    return json.loads(raw)
            except RedisError:
                available = False
                self.retry_after = self.clock() + 5
        logging.info("cache_read=%s", "miss" if available else "bypass")
        item = items.read_item(item_id, partition_key=tenant)
        if available:
            try:
                apply(cache_factory(), item, fill=True)
            except RedisError:
                self.retry_after = self.clock() + 5
        return item


reader = CacheReader()


@app.route("/items/<item_id>", methods=["GET", "PUT", "DELETE"])
def item_route(item_id):
    tenant = caller()
    if not re.fullmatch(r"[A-Za-z0-9_-]{1,100}", item_id):
        abort(400)
    items = database().get_container_client("items")
    try:
        if request.method == "GET":
            item = reader.read(items, cache, tenant, item_id)
            if item["isDeleted"]:
                abort(404)
            return jsonify(version=item["version"], value=item["value"])
        deleted = request.method == "DELETE"
        body = {} if deleted else request.get_json()
        if not deleted and (not isinstance(body, dict) or "value" not in body):
            abort(400)
        result = committed_write(items, tenant, item_id, body.get("value"), deleted)
        if result is None:
            abort(409)
        return jsonify(version=result["version"], isDeleted=deleted)
    except CosmosResourceNotFoundError:
        abort(404)
    except CosmosHttpResponseError:
        abort(503)
