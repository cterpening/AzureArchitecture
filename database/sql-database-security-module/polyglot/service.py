"""Run either the document catalog API or the transactional order API."""
import hashlib
import json
import os
import re
import uuid
from contextlib import closing
from functools import cache
from urllib.parse import quote

from azure.cosmos import CosmosClient, exceptions
from azure.identity import ManagedIdentityCredential
import certifi
from flask import Flask, jsonify, request
import pytds
import requests


SKU = re.compile(r"[A-Z0-9_-]{1,40}\Z")
CURRENCY = re.compile(r"[A-Z]{3}\Z")
app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 65536


@cache
def identity():
    return ManagedIdentityCredential(client_id=os.getenv("IDENTITY_CLIENT_ID"))


@cache
def catalog():
    endpoint = os.environ["COSMOS_ENDPOINT"]
    auth = identity() if not os.environ.get("LOCAL_TEST") else os.environ["COSMOS_TEST_KEY"]
    client = CosmosClient(endpoint, credential=auth, enable_endpoint_discovery=not bool(os.environ.get("LOCAL_TEST")),
                          connection_verify=not bool(os.environ.get("LOCAL_TEST")))
    return client.get_database_client(os.environ["COSMOS_DATABASE"]).get_container_client(os.environ["COSMOS_CONTAINER"])


def sql_connection():
    args = {"server": os.environ["SQL_HOST"], "database": os.environ["SQL_DATABASE"], "timeout": 30, "login_timeout": 30}
    if os.environ.get("LOCAL_TEST"):
        args.update(user=os.environ["SQL_USER"], password=os.environ["SQL_PASSWORD"])
    else:
        args.update(cafile=certifi.where(), validate_host=True,
                    access_token_callable=lambda: identity().get_token("https://database.windows.net/.default").token)
    return pytds.connect(**args)


def order_result(conn, order_id):
    with closing(conn.cursor()) as cur:
        cur.execute("SELECT request_hash,currency,total_cents FROM dbo.CommerceOrder WHERE order_id=%s", (order_id,))
        header = cur.fetchone()
        if header is None:
            return None
        cur.execute("SELECT sku,quantity,unit_cents,catalog_revision FROM dbo.CommerceOrderLine WHERE order_id=%s ORDER BY sku", (order_id,))
        return header[0], {"order_id": order_id, "currency": header[1], "total_cents": header[2],
                           "lines": [{"sku": row[0], "quantity": row[1], "unit_cents": row[2],
                                      "catalog_revision": row[3]} for row in cur.fetchall()]}


def load_product(sku):
    base = os.environ["CATALOG_URL"].rstrip("/")
    headers = {}
    if not os.environ.get("LOCAL_TEST"):
        headers["Authorization"] = "Bearer " + identity().get_token(os.environ["CATALOG_AUDIENCE"].rstrip("/") + "/.default").token
    with requests.get(base + "/items/" + quote(sku, safe=""), headers=headers, timeout=5, allow_redirects=False) as response:
        if response.status_code == 404:
            return None
        if response.status_code != 200:
            raise requests.RequestException("Catalog backend failed")
        return response.json()


if os.environ.get("SERVICE") == "catalog":
    @app.get("/items/<sku>")
    def read_product(sku):
        if not SKU.fullmatch(sku):
            return jsonify(error="Invalid SKU"), 400
        try:
            product = catalog().read_item(item=sku, partition_key=sku)
        except exceptions.CosmosResourceNotFoundError:
            return jsonify(error="Unknown SKU"), 404
        result = {k: v for k, v in product.items() if not k.startswith("_")}
        result["catalog_revision"] = product["_etag"]
        return jsonify(result)
elif os.environ.get("SERVICE") == "orders":
    @app.get("/<uuid:order_id>")
    def read_order(order_id):
        with closing(sql_connection()) as conn:
            stored = order_result(conn, str(order_id))
        return jsonify(stored[1]) if stored else (jsonify(error="Unknown order"), 404)

    @app.post("/")
    def create_order():
        body = request.get_json(silent=True)
        try:
            order_id = str(uuid.UUID(body["order_id"]))
            lines = body["lines"]
            if not isinstance(lines, list) or not 1 <= len(lines) <= 50:
                raise ValueError()
            normalized = [(line["sku"], line["quantity"]) for line in lines]
            if (any(not isinstance(sku, str) or not SKU.fullmatch(sku) or type(qty) is not int or not 1 <= qty <= 10000
                    for sku, qty in normalized) or len({sku for sku, _ in normalized}) != len(normalized)):
                raise ValueError()
            normalized.sort()
        except (KeyError, TypeError, ValueError, AttributeError):
            return jsonify(error="Provide a UUID and 1–50 distinct SKUs with positive integral quantities."), 400
        signature = hashlib.sha256(json.dumps(normalized, separators=(",", ":")).encode()).hexdigest()

        def replay(saved):
            return jsonify(saved[1]) if saved[0] == signature else (jsonify(error="Order ID already has different lines"), 409)

        with closing(sql_connection()) as conn:
            saved = order_result(conn, order_id)
            if saved:
                return replay(saved)
        priced = []
        try:
            for sku, qty in normalized:
                product = load_product(sku)
                if product is None:
                    return jsonify(error="Unknown SKU", sku=sku), 422
                price, currency, revision = product["unit_cents"], product["currency"], product["catalog_revision"]
                if (product["id"] != sku or product["sku"] != sku or type(price) is not int or not 0 <= price <= 10**12
                        or not CURRENCY.fullmatch(currency) or not isinstance(revision, str) or not 1 <= len(revision) <= 80):
                    raise ValueError("Invalid catalog contract")
                priced.append((sku, qty, price, currency, revision))
        except (ValueError, TypeError, KeyError, requests.RequestException):
            return jsonify(error="Catalog temporarily unavailable or invalid"), 503
        if len({row[3] for row in priced}) != 1:
            return jsonify(error="An order must use one currency"), 422
        total = sum(q * price for _, q, price, _, _ in priced)
        with closing(sql_connection()) as conn:
            try:
                with closing(conn.cursor()) as cur:
                    cur.execute("INSERT INTO dbo.CommerceOrder(order_id,request_hash,currency,total_cents) VALUES (%s,%s,%s,%s)",
                                (order_id, signature, priced[0][3], total))
                    for sku, qty, price, _, revision in priced:
                        cur.execute("INSERT INTO dbo.CommerceOrderLine(order_id,sku,quantity,unit_cents,catalog_revision) VALUES (%s,%s,%s,%s,%s)",
                                    (order_id, sku, qty, price, revision))
                conn.commit()
            except pytds.DatabaseError:
                conn.rollback()
                saved = order_result(conn, order_id)
                if saved:
                    return replay(saved)
                raise
            return jsonify(order_result(conn, order_id)[1]), 201
else:
    raise RuntimeError("Set SERVICE to catalog or orders.")
