"""Run inside the deployed site or an independently hosted private control workload."""
import argparse
import os
import sys

from azure.identity import ManagedIdentityCredential
from web import PublishedAgent


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--expect", type=int, choices=[200, 403], required=True)
    args = parser.parse_args()
    with ManagedIdentityCredential(client_id=os.environ["AZURE_CLIENT_ID"]) as credential:
        endpoint = PublishedAgent(os.environ["FOUNDRY_APPLICATION"], credential)
        _, status = endpoint.answer("Reply with the single word ready.")
    print(f"Published agent returned HTTP {status}.")
    return 0 if status == args.expect else 1


if __name__ == "__main__":
    sys.exit(main())
