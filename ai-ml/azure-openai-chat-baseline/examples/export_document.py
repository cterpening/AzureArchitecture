"""Download a grounded Word document from a configured chat starter."""
import argparse
from pathlib import Path
import re
from uuid import UUID

from azure.identity import DefaultAzureCredential
import requests


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", required=True, help="Default App Service hostname in Azure public cloud")
    parser.add_argument("--audience", required=True, type=UUID, help="Entra API registration client ID")
    parser.add_argument("--brief", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if not re.fullmatch(r"(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+azurewebsites\.net", args.host):
        parser.error("Supply the default App Service hostname without a URL path.")
    if args.output.exists():
        parser.error("The output file already exists.")
    with DefaultAzureCredential() as credential:
        token = credential.get_token(f"api://{args.audience}/.default").token
        response = requests.post(f"https://{args.host}/api/documents",
                                 json={"brief": args.brief}, headers={"Authorization": "Bearer " + token},
                                 timeout=(5, 180), allow_redirects=False)
    if response.status_code != 200:
        parser.exit(1, f"Export failed with HTTP {response.status_code}.\n")
    if response.headers.get("Content-Type") != "application/vnd.openxmlformats-officedocument.wordprocessingml.document":
        parser.exit(1, "The server returned an unexpected file type.\n")
    with args.output.open("xb") as stream:
        stream.write(response.content)
    print(f"Saved {args.output} ({response.headers.get('X-Document-Cache', 'exported')}).")


if __name__ == "__main__":
    main()
