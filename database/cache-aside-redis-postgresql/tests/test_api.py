import os
from pathlib import Path
import sys
import time
import unittest
from unittest.mock import Mock, patch

from cryptography.hazmat.primitives.asymmetric import rsa
import jwt
import psycopg

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "app"))
import api
from workflow import Busy, Catalog, key


class ApiTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.signer = rsa.generate_private_key(public_exponent=65537, key_size=2048)

    def setUp(self):
        self.client = api.app.test_client()
        self.store = self.enterContext(patch.object(api, "catalog"))
        self.enterContext(patch.dict(os.environ, TENANT_ID="tenant", API_AUDIENCE="catalog"))
        jwks = self.enterContext(patch("auth.jwks"))
        jwks.return_value.get_signing_key_from_jwt.return_value.key = self.signer.public_key()

    def headers(self, **overrides):
        claims = dict(exp=int(time.time()) + 60, tid="tenant", oid="caller", aud="catalog",
                      iss="https://login.microsoftonline.com/tenant/v2.0", roles=["Cache.Items.ReadWrite"])
        return {"Authorization": "Bearer " + jwt.encode(claims | overrides, self.signer, algorithm="RS256")}

    def test_token_and_role(self):
        for headers, code in [({}, 401), (self.headers(aud="wrong"), 401),
                              (self.headers(tid="other"), 401), (self.headers(roles=[]), 403)]:
            self.assertEqual(self.client.get("/items/id", headers=headers).status_code, code)
        self.store.read.assert_not_called()

    def test_api_crud_and_empty_value(self):
        headers = self.headers()
        self.assertEqual(self.client.put("/items/id", json={"value": ""}, headers=headers).status_code, 204)
        self.store.write.assert_called_with("tenant:caller", "id", "")
        self.store.read.return_value = ""
        self.assertEqual(self.client.get("/items/id", headers=headers).json, {"value": ""})
        self.assertEqual(self.client.delete("/items/id", headers=headers).status_code, 204)
        self.store.write.assert_called_with("tenant:caller", "id", None)
        self.store.read.return_value = None
        self.assertEqual(self.client.get("/items/id", headers=headers).status_code, 404)

    def test_reject_inputs_and_dependency_failure(self):
        headers = self.headers()
        for data in [{}, {"value": 2}, {"value": "x" * 2049}, {"value": "\0"}]:
            self.assertEqual(self.client.put("/items/id", headers=headers, json=data).status_code, 400)
        self.assertEqual(self.client.get("/items/bad.key", headers=headers).status_code, 400)
        for exc in (Busy(), psycopg.OperationalError("unavailable")):
            self.store.read.side_effect = exc
            self.assertEqual(self.client.get("/items/id", headers=headers).status_code, 503)

    def test_key_namespace_and_budget(self):
        self.assertNotEqual(key("a", "bc"), key("ab", "c"))
        self.assertNotIn("caller", key("caller", "id"))
        for ttl in (0, 3601):
            with self.assertRaises(ValueError):
                Catalog(Mock(), Mock(), ttl)
