"""Function-key protected HTTP comparison of AI Builder and Document Intelligence geometry."""
import json

import azure.functions as func

from geometry import match


app = func.FunctionApp(http_auth_level=func.AuthLevel.FUNCTION)


@app.route(route="match", methods=["POST"])
def match_objects(req: func.HttpRequest):
    try:
        result = match(req.get_json())
    except (TypeError, ValueError, KeyError, IndexError) as error:
        return func.HttpResponse(json.dumps({"error": str(error)}), status_code=400, mimetype="application/json")
    return func.HttpResponse(json.dumps(result, allow_nan=False), mimetype="application/json")
