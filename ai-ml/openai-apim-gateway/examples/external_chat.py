"""Call an APIM external-Entra chat operation using a federated workload credential."""
import argparse
import os
from urllib.parse import urlsplit

from azure.identity import WorkloadIdentityCredential
import requests


def chat(gateway, audience, prompt, credential, session):
    url = urlsplit(gateway)
    if url.scheme != "https" or not url.hostname or url.username or url.password or url.path not in ("", "/") or url.query or url.fragment:
        raise ValueError("Supply the trusted HTTPS gateway origin without a path or embedded credentials.")
    token = credential.get_token(f"api://{audience}/.default")
    response = session.post(
        gateway.rstrip("/") + "/openai-entra/deployments/gpt-4o/chat/completions",
        params={"api-version": "2024-10-21"},
        headers={"Authorization": f"Bearer {token.token}"},
        json={"messages": [{"role": "user", "content": prompt}]},
        allow_redirects=False,
        timeout=(5, 60),
    )
    if 300 <= response.status_code < 400:
        raise RuntimeError("The gateway redirected the request.")
    response.raise_for_status()
    return response.json()["choices"][0]["message"]["content"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gateway", required=True)
    parser.add_argument("--audience", required=True, help="Gateway API application ID")
    parser.add_argument("--prompt", required=True)
    args = parser.parse_args()
    with WorkloadIdentityCredential(tenant_id=os.environ["AZURE_TENANT_ID"],
                                    client_id=os.environ["AZURE_CLIENT_ID"],
                                    token_file_path=os.environ["AZURE_FEDERATED_TOKEN_FILE"]) as identity, requests.Session() as http:
        print(chat(args.gateway, args.audience, args.prompt, identity, http))
