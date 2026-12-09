import json
import logging

import azure.functions as func

from access import caller, Denied
from services import catalog
from workflow import command_id, Conflict, DB_ERRORS, item_key

app = func.FunctionApp()


def response(body, status):
    return func.HttpResponse(json.dumps(body), status_code=status, mimetype="application/json")


@app.route(route="items/{item}", methods=["PUT", "DELETE"], auth_level=func.AuthLevel.ANONYMOUS)
def coordinate(req: func.HttpRequest):
    try:
        owner = caller(req.headers.get("Authorization"))
        key = item_key(owner, req.route_params["item"])
        operation = command_id(req.headers.get("Idempotency-Key"))
        value = None
        if req.method == "PUT":
            if len(req.get_body()) > 8192:
                return response({"error": "Body exceeds 8 KiB."}, 413)
            body = req.get_json()
            if not isinstance(body, dict) or not isinstance(body.get("value"), str):
                raise ValueError("Supply a JSON object with a string value.")
            value = body["value"]
        revision, cached = catalog().write(key, operation, value)
        if cached is None:
            return response({"operation": operation, "revision": revision, "status": "pending"}, 202)
        return response({"operation": operation, "revision": revision, "cacheRevision": cached, "status": "complete"}, 200)
    except Denied as exc:
        return response({"error": "Access unavailable"}, exc.status)
    except Conflict as exc:
        return response({"error": str(exc)}, 409)
    except ValueError as exc:
        return response({"error": str(exc)}, 400)
    except DB_ERRORS:
        return response({"error": "SQL unavailable. Reuse the same Idempotency-Key."}, 503)


@app.timer_trigger(schedule="0 * * * * *", arg_name="tick", run_on_startup=False, use_monitor=True)
def repair(tick: func.TimerRequest):
    logging.info("Synchronized %s pending cache keys.", catalog().repair())
