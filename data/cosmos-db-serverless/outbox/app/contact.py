"""Issue an authenticated command or replay a retained event directly to the projection."""
import argparse
import os

from azure.cosmos import CosmosClient
from azure.identity import DefaultAzureCredential

from workflow import commit, project, validate


def main():
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    change = commands.add_parser("set-name")
    change.add_argument("contact")
    change.add_argument("expected_version", type=int)
    change.add_argument("name")
    repair = commands.add_parser("repair-view")
    repair.add_argument("contact")
    repair.add_argument("first_version", type=int)
    repair.add_argument("last_version", type=int)
    args = parser.parse_args()
    with DefaultAzureCredential() as credential, CosmosClient(os.environ["COSMOS_ENDPOINT"], credential) as client:
        db = client.get_database_client(os.environ["DATABASE"])
        source = db.get_container_client("contact-events")
        if args.command == "set-name":
            event = commit(source, args.contact, args.expected_version, args.name)
            print(f"Committed {event['id']} for {args.contact}.")
        else:
            validate(args.contact, args.first_version, "repair")
            validate(args.contact, args.last_version, "repair")
            if args.first_version > args.last_version:
                parser.error("The last version must be at least the first version.")
            views = db.get_container_client("contact-views")
            for version in range(args.first_version, args.last_version + 1):
                event = source.read_item(f"event-{version}", partition_key=args.contact)
                project(views, event)
            print(f"Replayed through version {args.last_version} for {args.contact}.")


if __name__ == "__main__":
    main()
