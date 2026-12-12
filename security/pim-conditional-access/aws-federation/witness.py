"""Verify the assigned and excluded pilot sign-ins and the actual AWS STS session identity."""

import argparse
from contextlib import closing
import hashlib
import json
from datetime import datetime, timedelta, timezone
from pathlib import Path
import re
from urllib.request import Request, HTTPRedirectHandler, build_opener
from uuid import UUID


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def profile(value):
    p = dict(value)
    for key in (
        "tenant",
        "application",
        "assigned",
        "excluded",
        "success_event",
        "denial_event",
    ):
        p[key] = str(UUID(p[key]))
    if (
        p["assigned"] == p["excluded"]
        or p["success_event"] == p["denial_event"]
        or not re.fullmatch(r"[0-9]{12}", p["account"])
    ):
        raise ValueError(
            "Supply distinct pilot users and sign-in events and a twelve-digit AWS account."
        )
    return p


def check_signin(row, p, person, event, code, now):
    time = datetime.fromisoformat(row["createdDateTime"].replace("Z", "+00:00"))
    expected = (p[event], p[person], p["application"], code, True)
    actual = (
        row["id"].lower(),
        row["userId"].lower(),
        row["appId"].lower(),
        row["status"]["errorCode"],
        row["isInteractive"],
    )
    if (
        actual != expected
        or time.tzinfo is None
        or not now - timedelta(minutes=30) <= time <= now + timedelta(seconds=30)
    ):
        raise ValueError(
            "The selected Entra sign-in does not match the pilot identity, application, time window or assignment decision."
        )


def verify(p, read_event, assume, identify, assertion, now):
    success = read_event(p["success_event"])
    denial = read_event(p["denial_event"])
    check_signin(success, p, "assigned", "success_event", 0, now)
    check_signin(denial, p, "excluded", "denial_event", 50105, now)
    session = success["userPrincipalName"]
    if not re.fullmatch(r"[a-zA-Z0-9_+=,.@-]{2,64}", session):
        raise ValueError("Use a pilot UPN that is valid as an AWS role session name.")
    role = "arn:aws:iam::" + p["account"] + ":role/EntraFederationWitness"
    provider = "arn:aws:iam::" + p["account"] + ":saml-provider/EntraPilot"
    result = assume(
        RoleArn=role,
        PrincipalArn=provider,
        SAMLAssertion=assertion,
        DurationSeconds=900,
    )
    expected = (
        "arn:aws:sts::"
        + p["account"]
        + ":assumed-role/EntraFederationWitness/"
        + session
    )
    if (
        result.get("Issuer", "").lower()
        != "https://sts.windows.net/" + p["tenant"] + "/"
        or result.get("Audience") != "https://signin.aws.amazon.com/saml"
        or result.get("Subject", "").casefold() != session.casefold()
        or result["AssumedRoleUser"]["Arn"] != expected
    ):
        raise ValueError(
            "STS returned a different tenant, subject, recipient or role session."
        )
    caller = identify(result["Credentials"])
    if (
        caller["Arn"] != expected
        or caller["Account"] != p["account"]
        or caller["UserId"] != result["AssumedRoleUser"]["AssumedRoleId"]
    ):
        raise ValueError("The issued credentials do not identify the expected caller.")
    return {
        "role": role,
        "assigned_event": p["success_event"],
        "excluded_event": p["denial_event"],
        "denial_code": 50105,
        "session_sha256": hashlib.sha256(caller["Arn"].encode()).hexdigest(),
    }


def main():
    import boto3
    from botocore import UNSIGNED
    from botocore.config import Config
    from azure.identity import AzureCliCredential

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", type=Path)
    parser.add_argument(
        "assertion",
        type=Path,
        help="Private file containing the assigned user's current base64 SAMLResponse.",
    )
    args = parser.parse_args()
    p = profile(json.loads(args.profile.read_text()))
    assertion = args.assertion.read_text().strip()
    if not 4 <= len(assertion) <= 100_000:
        raise ValueError("Invalid assertion length.")
    with AzureCliCredential(tenant_id=p["tenant"]) as cred:
        token = cred.get_token("https://graph.microsoft.com/.default").token

        def read_event(key):
            url = "https://graph.microsoft.com/v1.0/auditLogs/signIns/" + str(UUID(key))
            with build_opener(NoRedirect()).open(
                Request(url, headers={"Authorization": "Bearer " + token}), timeout=15
            ) as response:
                return json.load(response)

        common = {
            "region_name": "us-east-1",
            "endpoint_url": "https://sts.us-east-1.amazonaws.com",
        }
        with closing(
            boto3.client("sts", config=Config(signature_version=UNSIGNED), **common)
        ) as sts:

            def identify(credentials):
                with closing(
                    boto3.client(
                        "sts",
                        aws_access_key_id=credentials["AccessKeyId"],
                        aws_secret_access_key=credentials["SecretAccessKey"],
                        aws_session_token=credentials["SessionToken"],
                        **common,
                    )
                ) as issued:
                    return issued.get_caller_identity()

            print(
                json.dumps(
                    verify(
                        p,
                        read_event,
                        sts.assume_role_with_saml,
                        identify,
                        assertion,
                        datetime.now(timezone.utc),
                    ),
                    indent=2,
                )
            )


if __name__ == "__main__":
    main()
