import os

from flask import Flask, jsonify, request
import requests

from access import caller, Denied
from services import catalog
from workflow import Conflict, DB_ERRORS, item_key

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 8192


@app.route("/items/<item>", methods=["GET", "PUT", "DELETE"])
def items(item):
    try:
        owner = caller(request.headers.get("Authorization"))
        key = item_key(owner, item)
        if request.method == "GET":
            row = catalog().read(key, int(request.args.get("minimumRevision", 0)))
            if row is None or row[1] is None:
                return jsonify(revision=row[0] if row else 0), 404
            return jsonify(revision=row[0], value=row[1])
        response = requests.request(request.method, os.environ["COORDINATOR_URL"] + "/api/items/" + item,
                                    data=request.get_data(), headers={
                                        "Authorization": request.headers["Authorization"],
                                        "Content-Type": "application/json",
                                        "Idempotency-Key": request.headers.get("Idempotency-Key", "")},
                                    timeout=(3, 12), allow_redirects=False)
        return response.content, response.status_code, {"Content-Type": "application/json"}
    except Denied as exc:
        return jsonify(error="Access unavailable"), exc.status
    except Conflict as exc:
        return jsonify(error=str(exc)), 409
    except ValueError as exc:
        return jsonify(error=str(exc)), 400
    except (*DB_ERRORS, requests.RequestException):
        return jsonify(error="Service unavailable. Retry a write with the same Idempotency-Key."), 503
