"""Print a release definition or register the pinned image as a hosted agent version."""
import argparse
import hashlib
import json
import re
import time

from azure.ai.projects import AIProjectClient
from azure.ai.projects.models import ContainerConfiguration, HostedAgentDefinition, ProtocolVersionRecord
from azure.core.exceptions import ResourceNotFoundError
from azure.identity import DefaultAzureCredential


def definition(image, search_endpoint):
    if not re.fullmatch(r"[a-z0-9]+\.azurecr\.io/chat-agent@sha256:[0-9a-f]{64}", image):
        raise ValueError("Supply the immutable chat-agent image digest in your Azure Container Registry.")
    if not re.fullmatch(r"https://[a-z0-9-]+\.search\.windows\.net", search_endpoint):
        raise ValueError("Supply the deployed Search endpoint.")
    return HostedAgentDefinition(
        container_configuration=ContainerConfiguration(image=image), cpu="1", memory="2Gi",
        protocol_versions=[ProtocolVersionRecord(protocol="responses", version="2.0.0")],
        environment_variables={"SEARCH_ENDPOINT": search_endpoint, "AZURE_AI_MODEL_DEPLOYMENT_NAME": "chat-model",
                               "PYTHONNOUSERSITE": "1"},
    )


def select_release(agents, config):
    key = hashlib.sha256(json.dumps(config.as_dict(), sort_keys=True).encode()).hexdigest()
    try:
        latest = next(iter(agents.list_versions("grounded-chat", limit=1, order="desc")), None)
    except ResourceNotFoundError:
        latest = None
    if latest and (latest.metadata or {}).get("starter_release") == key:
        return latest
    return agents.create_version("grounded-chat", definition=config, metadata={"starter_release": key})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True)
    parser.add_argument("--image", required=True)
    parser.add_argument("--search", required=True)
    parser.add_argument("--register", action="store_true", help="Create a billable hosted agent version in Azure.")
    args = parser.parse_args()
    config = definition(args.image, args.search)
    if not args.register:
        print(json.dumps(config.as_dict(), indent=2))
        return
    if not re.fullmatch(r"https://[a-z0-9-]+\.services\.ai\.azure\.com/api/projects/chat", args.project):
        parser.error("Use the HTTPS project endpoint from the infrastructure outputs.")
    with AIProjectClient(endpoint=args.project, credential=DefaultAzureCredential(), allow_preview=True) as project:
        version = select_release(project.agents, config)
        print(f"Checking grounded-chat version {version.version}.", flush=True)
        for _ in range(90):
            current = project.agents.get_version("grounded-chat", version.version)
            if current.status == "active" and current.instance_identity:
                print("agent_principal_id=" + current.instance_identity.principal_id)
                return
            if current.status in ("deleted", "deleting", "failed"):
                raise SystemExit(f"Version {version.version} reached {current.status}. Inspect it in Foundry.")
            time.sleep(10)
        raise SystemExit(f"Version {version.version} is still pending. Inspect that version before retrying.")


if __name__ == "__main__":
    main()
