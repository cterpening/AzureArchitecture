# Office supply approval with two agents

An employee submits an office supply request. An intake agent extracts an item and quantity from the three-item catalog. A purchasing agent compares that plan with the employee’s message and the catalog price. The workflow saves each result in Cosmos DB. A second person must approve the request before a private stockroom service can issue a receipt. The service uses integer cents and limits an order to $250. Requests the reviewer refers, and requests over the cap, stay out of the approval queue. [Architecture Center workflow](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/idea/multiple-agent-workflow-automation)

## Deployment

Use the same resource group for the existing private Azure Container Apps environment, Azure OpenAI account, registry and Cosmos DB for NoSQL account. Supply a Log Analytics workspace ID and a model deployment that supports structured output through the Azure OpenAI v1 Responses API. Allow these services' private DNS and data paths from the environment. The registry must support the AcrPull role and managed-identity image pulls. Build the image from this directory, publish it to the designated registry, and supply its full repository and SHA-256 digest. [Azure OpenAI Responses](https://learn.microsoft.com/en-us/azure/ai-foundry/openai/how-to/responses) · [Internal Container Apps connectivity](https://learn.microsoft.com/en-us/azure/container-apps/connect-apps)

Choose either [Terraform](terraform/main.tf) or [Bicep](bicep/main.bicep). Supply the resource names, identity tenant, audiences and ownership tags. The templates create two internal-only apps, two managed identities, two separately scoped Cosmos DB containers and a Cosmos data-plane diagnostic export. Both identities can pull the image. Only the coordinator identity receives the Azure OpenAI inference role. Use separate Terraform state from the parent starter. For Bicep, the [synthetic parameters](tests/infra.example.json) illustrate the input names. Replace all fixture values before deployment.

Register two single-tenant Entra APIs and configure version 2 access tokens. The workflow exposes delegated scope `Orders.Access` and user roles `Orders.Submit` and `Orders.Approve`. Assign the roles to the pilot employee and approver groups. The stockroom exposes application role `Orders.Issue` on `api://<stockroom-application-id>`. Assign it to the workflow managed identity after provisioning. Pass the application registration GUIDs as their audiences. Both services validate the signature, tenant, issuer, audience and expiry. The stockroom also checks the coordinator’s service principal object ID.

From a client application in the same Container Apps environment, use a UUID for the request and retain it on retry. Send a delegated workflow token in the Authorization bearer header.

| Method and path | Caller | Result |
| --- | --- | --- |
| `POST /requests/{id}` | Employee | Submit `{"message":"Send three boxes of A4 paper"}`. Reusing the ID with different text returns 409. |
| `POST /requests/{id}/review` | Same employee | Run the remaining agents. The request reaches approval or referral. |
| `GET /requests/{id}` | Employee or approver | Inspect the plan, review, total and current state. |
| `POST /requests/{id}/decision` | Separate approver | Send `{"decision":"approve"}` or `{"decision":"deny"}`. The decision is durable. |
| `POST /requests/{id}/dispatch` | Approver | Use the coordinator identity to issue the approved order. A retry returns the same receipt. |

## Local verification

In a Python 3.13 virtual environment, install `requirements.txt`. Run `python tests/verify_tokens.py`, then start Docker and run `python tests/verify.py`. The latter starts a disposable Microsoft Cosmos DB emulator bound to loopback, runs both Microsoft Agent Framework agents and both API applications, and removes the emulator afterward. The fixture transport supplies model responses and interrupts the reviewer once. The test restarts the coordinator and drops a stockroom acknowledgement after persistence. The orders ledger must contain exactly one 1,920-cent order. It also checks role separation, self-approval, denial and changed request IDs.

Run `python tests/verify_infra.py --bicep bicep` from this directory. In the Terraform directory run `terraform init -backend=false`, `terraform validate` and `terraform test`. Local checks cover the compiled deployment graph, mock plans, signature validation, durable handoffs and retry behavior. A tenant pilot still needs to demonstrate private ingress, role propagation, actual managed-identity tokens and hosted model behavior on representative requests.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
