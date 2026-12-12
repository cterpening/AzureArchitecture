"""Exercise the Entra sign-in checks and AWS STS operation contracts with synthetic receipts."""

from copy import deepcopy
from datetime import datetime, timezone, timedelta
import json
from pathlib import Path
import sys
import unittest

import boto3
from botocore.stub import Stubber

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from witness import profile, verify


class WitnessTests(unittest.TestCase):
    def setUp(self):
        self.p = profile(json.loads((ROOT / "profile.example.json").read_text()))
        self.now = datetime.now(timezone.utc)
        self.upn = "assigned@example.test"
        self.arn = (
            "arn:aws:sts::111122223333:assumed-role/EntraFederationWitness/" + self.upn
        )
        self.role = "arn:aws:iam::111122223333:role/EntraFederationWitness"
        self.provider = "arn:aws:iam::111122223333:saml-provider/EntraPilot"
        self.uid = "AROATESTWITNESS:" + self.upn
        self.events = {}
        for person, event, code in [
            ("assigned", "success_event", 0),
            ("excluded", "denial_event", 50105),
        ]:
            self.events[self.p[event]] = {
                "id": self.p[event],
                "userId": self.p[person],
                "appId": self.p["application"],
                "status": {"errorCode": code},
                "isInteractive": True,
                "createdDateTime": self.now.isoformat(),
                "userPrincipalName": (
                    self.upn if person == "assigned" else "excluded@example.test"
                ),
            }
        self.result = {
            "Subject": self.upn,
            "Issuer": "https://sts.windows.net/" + self.p["tenant"] + "/",
            "Audience": "https://signin.aws.amazon.com/saml",
            "Credentials": {
                "AccessKeyId": "ASIA" + "1" * 16,
                "SecretAccessKey": "x" * 40,
                "SessionToken": "fixture-only",
                "Expiration": self.now + timedelta(minutes=15),
            },
            "AssumedRoleUser": {"Arn": self.arn, "AssumedRoleId": self.uid},
        }
        self.caller = {"Account": "111122223333", "Arn": self.arn, "UserId": self.uid}
        self.assertion = "Zml4dHVyZS1vbmx5"

    def invoke(self, result=None, caller=None):
        return verify(
            self.p,
            self.events.__getitem__,
            lambda **_: result or self.result,
            lambda _: caller or self.caller,
            self.assertion,
            self.now,
        )

    def test_sdk_contracts(self):
        sts = boto3.client(
            "sts",
            region_name="us-east-1",
            aws_access_key_id="test",
            aws_secret_access_key="test",
        )
        self.addCleanup(sts.close)
        with Stubber(sts) as stub:
            stub.add_response(
                "assume_role_with_saml",
                self.result,
                {
                    "RoleArn": self.role,
                    "PrincipalArn": self.provider,
                    "SAMLAssertion": self.assertion,
                    "DurationSeconds": 900,
                },
            )
            stub.add_response("get_caller_identity", self.caller, {})

            def identify(creds):
                self.assertEqual(creds, self.result["Credentials"])
                return sts.get_caller_identity()

            receipt = verify(
                self.p,
                self.events.__getitem__,
                sts.assume_role_with_saml,
                identify,
                self.assertion,
                self.now,
            )
            stub.assert_no_pending_responses()
        self.assertEqual(receipt["denial_code"], 50105)
        self.assertNotIn("Credentials", receipt)
        self.assertNotIn(self.upn, json.dumps(receipt))

    def test_provenance(self):
        for field, value in [
            ("userId", self.p["assigned"]),
            ("id", self.p["success_event"]),
            ("appId", self.p["tenant"]),
            ("isInteractive", False),
            ("createdDateTime", (self.now - timedelta(hours=2)).isoformat()),
            ("status", {"errorCode": 53003}),
        ]:
            with self.subTest(field=field):
                original = deepcopy(self.events)
                self.events[self.p["denial_event"]][field] = value
                with self.assertRaises(ValueError):
                    self.invoke()
                self.events = original

    def test_other_session(self):
        for result in [
            self.result | {"Subject": "other@example.test"},
            self.result | {"Audience": "urn:other"},
            self.result | {"Issuer": "https://example.test/"},
            self.result
            | {"AssumedRoleUser": {"Arn": self.arn + "2", "AssumedRoleId": self.uid}},
        ]:
            with self.assertRaises(ValueError):
                self.invoke(result=result)
        with self.assertRaises(ValueError):
            self.invoke(caller=self.caller | {"Account": "333322221111"})

    def test_distinct(self):
        with self.assertRaises(ValueError):
            profile(self.p | {"excluded": self.p["assigned"]})


if __name__ == "__main__":
    unittest.main()
