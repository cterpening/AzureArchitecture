# Route requests across a pool of agents

A private AKS service selects an inventory or shipping specialist from a versioned registry. Azure AI Search returns the nearest sample utterances within the caller's authorized capability and catalog edition. A clear match goes directly to the registered model deployment. For an ambiguous match, the selector model can choose one of four eligible agents or abstain. If the selected deployment is temporarily unavailable, the factory tries one other eligible deployment. The API retains the last four turns for an hour in a Cosmos DB partition derived from the Entra principal and conversation ID. [Dynamic AI agents at scale](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/ai-agents-at-scale)

## Deploy the pilot

1. Use a private AKS cluster with OIDC, workload identity and the metrics API. Provide a dedicated Azure AI Search service with data-plane RBAC, a Cosmos DB for NoSQL account, an Azure OpenAI account with a custom subdomain, and a Log Analytics workspace. Put the services in the same resource group for this companion. Configure private DNS and private endpoints reachable by the pods and the catalog publisher. Allow the cluster to reach Entra and pull the image from the pilot registry.
2. Choose the Terraform or Bicep root to create the workload identity, federation, service grants and conversation store. Use one owner for the account's diagnostic settings. The factory has Search Index Data Reader on the dedicated search service, Cognitive Services OpenAI User on the model account and Cosmos data access scoped to the conversation container. [Azure AI built-in roles](https://learn.microsoft.com/azure/role-based-access-control/built-in-roles/ai-machine-learning)
3. Register a single-tenant API application that issues v2 access tokens. Define and assign the application roles `Pool.inventory` and `Pool.shipping` to the intended callers. Use its application ID for `AUDIENCE`. Send a bearer token for that application to the factory through the private service. Each turn requires a tenant object ID and its matching capability role.
4. Configure an embeddings deployment that supports custom dimensions, a chat deployment that supports structured JSON schema, and the specialist deployments referenced in `agents.json`. To add a specialist, supply its ID, capability, instructions, deployment and representative utterances. Grant the publishing identity Search Service Contributor, Search Index Data Contributor and Cognitive Services OpenAI User on these pilot services. With that identity signed in, run the publisher from a host with private connectivity.

```sh
python -m pip install -r requirements.txt
python publish.py --search pilot-search --index agents --openai pilot-models --embedding embedding --dimensions 256
```

5. Wait until the edition is searchable on the pilot service. Build the Dockerfile from this directory with the same catalog, publish the image to your registry, then copy `settings.example.json` to a local settings file. Supply the image digest, the identity client ID and database name from infrastructure outputs, the application audience, and the private services' resource names. Render the workload and apply it to the pilot cluster.

```sh
python render.py settings.local.json > factory.yaml
kubectl apply -f factory.yaml
kubectl -n agent-pool rollout status deployment/factory
```

6. Call `POST /turn` with a bearer token and a body such as `{"conversation":"ec3e8536-eef3-40de-8f0a-ccbfc45f97c2","capability":"inventory","query":"Where can I check safety stock for this part?"}`. The response includes the agent ID, selection method and number of attempts. A missing role returns 403, a capability mismatch or rejected choice returns 422, and exhausted transient failures return 503. Retry catalog publication after a partial upload. Previous editions use distinct document keys so a rollout can be reversed by restoring the previous image.

## Reproduce the checks

From this directory, with Docker and Python 3.13 available, install the runtime requirements and `redis==8.2.0 httpx==0.29.0 PyYAML`. Run `python drill.py`, `python tests/verify_infra.py --bicep bicep`, then run `terraform init -backend=false` and `terraform test` in `terraform/`.

The drill builds a real Redis HNSW index containing 248 utterances from 244 registered agents. The local HTTP model fixture supplies deterministic embeddings and selector responses. Requests use the production routing code and Azure request shapes. The drill checks direct selection, ambiguous selection, a different capability, unlisted choices, read-only failover, two unavailable agents, catalog replay, a partial upload, scoped conversation history and a conditional-write retry. Azure AI Search ranking, live model quality and quotas, Entra role propagation, private endpoint connectivity and AKS autoscaling need a tenant pilot using representative traffic.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
