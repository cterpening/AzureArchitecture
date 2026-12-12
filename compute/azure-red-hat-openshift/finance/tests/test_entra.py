from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from entra import configure


class Auth(unittest.TestCase):
    def test_existing_provider_and_revision(self):
        tenant, client = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
        other = {"name": "corporate", "type": "Keystone"}
        src = {"apiVersion": "config.openshift.io/v1", "kind": "OAuth", "metadata": {"name": "cluster", "resourceVersion": "42"},
               "spec": {"tokenConfig": {"accessTokenMaxAgeSeconds": 3600}, "identityProviders": [other]}}
        configured = configure(src, tenant, client, "finance-login")
        self.assertEqual(configured["metadata"]["resourceVersion"], "42")
        self.assertEqual(configured["spec"]["tokenConfig"], src["spec"]["tokenConfig"])
        existing, oidc = configured["spec"]["identityProviders"]
        self.assertEqual(existing, other)
        self.assertEqual(oidc["openID"]["claims"]["groups"], ["groups"])
        self.assertEqual(oidc["openID"]["issuer"], f"https://login.microsoftonline.com/{tenant}/v2.0")
        self.assertEqual(configure(configured, tenant, client, "finance-login"), configured)
        configured["spec"]["identityProviders"][1]["type"] = "LDAP"
        with self.assertRaisesRegex(ValueError, "already belongs"):
            configure(configured, tenant, client, "finance-login")


if __name__ == "__main__":
    unittest.main()
