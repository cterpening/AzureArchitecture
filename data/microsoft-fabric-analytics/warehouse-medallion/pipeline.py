"""Package a Fabric Data Factory stored-procedure activity for a qualified SQL release."""

import argparse
import base64
import json
from pathlib import Path
from uuid import UUID
from promote import HERE, fingerprint


def pipeline(connection_id, release):
    connection_id = str(UUID(connection_id))
    parameters = {
        "batch": "String",
        "raw": "Int",
        "shipments": "Int",
        "on_time": "Int",
        "late_minutes": "Int",
    }
    values = {
        name: {
            "type": "String" if kind == "String" else "Int64",
            "value": {"type": "Expression", "value": "@pipeline().parameters." + name},
        }
        for name, kind in parameters.items()
    }
    values["build"] = {"type": "String", "value": fingerprint(release)}
    doc = {
        "properties": {
            "parameters": {name: {"type": kind} for name, kind in parameters.items()},
            "activities": [
                {
                    "name": "Conform and publish deliveries",
                    "type": "SqlServerStoredProcedure",
                    "dependsOn": [],
                    "policy": {"timeout": "0.00:30:00", "retry": 2, "retryIntervalInSeconds": 30},
                    "externalReferences": {"connection": connection_id},
                    "typeProperties": {
                        "storedProcedureName": "[gold].[ProcessDeliveryBatch]",
                        "storedProcedureParameters": values,
                    },
                }
            ],
        }
    }
    return {
        "displayName": "DeliveriesBronzeToGold",
        "definition": {
            "parts": [
                {
                    "path": "pipeline-content.json",
                    "payloadType": "InlineBase64",
                    "payload": base64.b64encode(json.dumps(doc).encode()).decode(),
                }
            ]
        },
    }


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--connection-id", required=True)
    cli.add_argument("--output", required=True, type=Path)
    args = cli.parse_args()
    args.output.write_text(
        json.dumps(pipeline(args.connection_id, (HERE / "release.sql").read_text()), indent=2),
        encoding="utf-8",
    )
