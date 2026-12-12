"""Exercise Graph paging, Kusto column mapping and the analyst's cross-product receipt."""

from copy import deepcopy
import json
from pathlib import Path
import sys
from types import SimpleNamespace
from unittest import TestCase, main
from urllib.error import HTTPError

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from collect import GRAPH, LOGS, collect
from reconcile import reconcile

F = json.loads((ROOT / "tests/case.example.json").read_text())


class Tenant:
    def __init__(self, mode="normal"):
        self.mode = mode
        self.requests = []

    def get_token(self, scope):
        return SimpleNamespace(token=scope)

    def fetch(self, url, token, body=None):
        self.requests.append((url, token))
        if url.startswith(GRAPH):
            assert token == GRAPH + "/SecurityIncident.Read.All"
            path = GRAPH + "/v1.0/security/incidents/742"
            if self.mode == "denied":
                raise HTTPError(url, 403, "Missing incident reader role", None, None)
            if "/alerts?" in url:
                return {"value": F["incident"]["alerts"][1:]}
            incident = deepcopy(F["incident"])
            incident["alerts"] = incident["alerts"][:1]
            incident["alerts@odata.nextLink"] = (
                path + "/alerts?$skiptoken=page2"
                if self.mode != "foreign"
                else "https://elsewhere.invalid/alerts"
            )
            return incident
        assert (
            url == LOGS + "/v1/workspaces/" + F["workspace"] + "/query"
            and token == "https://api.loganalytics.io/Data.Read"
        )
        assert "'742'" in body["query"] and "__INCIDENT__" not in body["query"]
        if self.mode == "partial":
            return {"error": {"code": "PartialError"}, "tables": []}
        fields = list(reversed(sorted(F["rows"][0])))
        return {
            "tables": [
                {
                    "name": "PrimaryResult",
                    "columns": [{"name": f} for f in fields],
                    "rows": [[r[f] for f in fields] for r in F["rows"]],
                }
            ]
        }


class Membership(TestCase):
    def read(self, t):
        return collect(
            "742",
            F["tenant"],
            F["workspace"],
            t,
            [
                "microsoftDefenderForEndpoint",
                "microsoftDefenderForOffice365",
                "microsoftDefenderForCloud",
            ],
            t.fetch,
        )

    def test_three_products(self):
        tenant = Tenant()
        result = self.read(tenant)
        self.assertEqual(len(result["members"]), 3)
        self.assertEqual(result["sentinelIncident"], F["rows"][0]["IncidentName"])
        self.assertEqual(len(tenant.requests), 3)

    def test_denied_and_partial(self):
        with self.assertRaises(HTTPError) as ctx:
            self.read(Tenant("denied"))
        self.assertEqual(ctx.exception.code, 403)
        with self.assertRaisesRegex(ValueError, "partial"):
            self.read(Tenant("partial"))

    def test_foreign_page(self):
        t = Tenant("foreign")
        with self.assertRaisesRegex(ValueError, "pagination"):
            self.read(t)
        self.assertEqual(len(t.requests), 1)

    def test_gaps_and_conflicts(self):
        for key, value in (
            ("Workspace", F["tenant"]),
            ("ProviderIncidentId", "741"),
            ("ProductName", "Other"),
            ("StartTime", "2026-12-10T10:00:00Z"),
            ("VendorOriginalId", "unmatched"),
        ):
            with self.subTest(key=key), self.assertRaises(ValueError):
                rows = deepcopy(F["rows"])
                rows[0][key] = value
                reconcile(F["incident"], rows, F["tenant"], F["workspace"])
        for rows in (F["rows"][:-1], F["rows"] + F["rows"][:1]):
            with self.assertRaises(ValueError):
                reconcile(F["incident"], rows, F["tenant"], F["workspace"])

    def test_required_product(self):
        with self.assertRaisesRegex(ValueError, "product signal missing"):
            reconcile(
                F["incident"],
                F["rows"],
                F["tenant"],
                F["workspace"],
                ["microsoftDefenderForIdentity"],
            )


if __name__ == "__main__":
    main()
