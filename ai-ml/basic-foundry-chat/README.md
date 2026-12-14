# Basic Microsoft Foundry chat

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Category** `ai-ml`. **Status** Paired learning starter with a locally tested hosted agent and web UI. Azure deployment, model quality and tenant sign-in need a target subscription.

A single-tenant App Service UI invokes a containerized Foundry agent through the project's agent-specific Responses endpoint. The agent retrieves passages from Azure AI Search, includes recent chat history and calls a model deployed on its Foundry account. Configure this dedicated starter independently of the existing Flask chat baseline. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/basic-microsoft-foundry-chat) · [Architecture and scope](ARCHITECTURE.md) · [Existing chat baseline](../azure-openai-chat-baseline/README.md)

| Stage | Resources or action |
| --- | --- |
| Foundation | Foundry account and project identities, one regional model deployment, Basic ACR and Search, a web identity, project invocation and image pull grants, and optional Foundry audit logs in Log Analytics. |
| Data and release | The operator seeds the dedicated Search index, builds both images, registers an immutable hosted agent version and obtains its instance identity. |
| UI | A second infrastructure pass grants Search Index Data Reader to that agent and creates the Basic Linux plan and Easy Auth web app. The web identity reads its login secret through a Key Vault reference and pulls the UI image. |

## Preview the foundation

For the private workload-spoke deployment, use the [Foundry chat landing-zone companion](landing-zone/README.md). It publishes a versioned agent and scopes the App Service identity's invocation grant to that Agent Application.

Choose a globally unique 6–17 character lowercase alphanumeric prefix beginning with a letter. This starter targets Azure public cloud. Check hosted-agent availability, regional model capacity, provider registration and tenant permissions before deploying. The local sample uses East US 2, regional Standard, GPT-5.1 version `2025-11-13` and capacity 10. Microsoft’s article also describes a Global Standard option. Set the model name, version, deployment SKU and capacity together if your approved offer differs. [Regional model review](../MODEL_INVENTORY.md) · [Hosted agent permissions](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/hosted-agent-permissions)

Use one infrastructure format for each environment. Run commands from this directory. Terraform creates the group. Bicep targets an existing group. Use the same prefix and region throughout. [Terraform](terraform/main.tf) · [Terraform inputs](terraform/terraform.tfvars.example) · [Bicep](bicep/main.bicep) · [Bicep inputs](bicep/main.bicepparam)

```bash
# Terraform 1.13.5, AzureRM 4.58.0
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Edit terraform/terraform.tfvars, then set ARM_SUBSCRIPTION_ID for AzureRM.
terraform -chdir=terraform init
terraform -chdir=terraform plan -out=foundation.plan
terraform -chdir=terraform apply foundation.plan
```

```bash
# Bicep alternative. Set PREFIX to your unique name and RG to the dedicated group.
az group create --name "$RG" --location eastus2
az deployment group what-if --resource-group "$RG" --template-file bicep/main.bicep --parameters prefix="$PREFIX"
az deployment group create --resource-group "$RG" --template-file bicep/main.bicep --parameters prefix="$PREFIX"
```

The deployment identity needs group-level resource access and permission to assign roles. The separate release operator needs Foundry Project Manager and applicable hosted-agent creation permissions, ACR build/push access, and Search Service Contributor and Search Index Data Contributor on the dedicated search service for the initial seed. Keep these permissions separate from the runtime identities. Wait for grants to propagate.

## Seed, build and register

Set `ACR`, `PROJECT` and `SEARCH` from the Terraform outputs `registry`, `project_endpoint` and `search_endpoint`, or the corresponding Bicep outputs `registryName`, `projectEndpointUrl` and `searchEndpoint`. Set `RELEASE` to a unique immutable build label, for example a source commit. Keep the UI tag assigned to its original image. The agent release records its OCI digest.

```bash
python -m venv .venv
# Activate the virtual environment, then authenticate the release identity.
python -m pip install -r agent/requirements.txt
python seed_index.py --endpoint "$SEARCH"
az acr build --registry "$ACR" --image "chat-agent:$RELEASE" --platform linux/amd64 agent
az acr build --registry "$ACR" --image "chat-ui:$RELEASE" --platform linux/amd64 ui
DIGEST=$(az acr repository show --name "$ACR" --image "chat-agent:$RELEASE" --query digest -o tsv)
IMAGE="$ACR.azurecr.io/chat-agent@$DIGEST"
python release.py --project "$PROJECT" --image "$IMAGE" --search "$SEARCH"
python release.py --project "$PROJECT" --image "$IMAGE" --search "$SEARCH" --register
```

The first release command prints the definition without making a network request. Registration uses the Foundry data plane and waits up to 15 minutes for that version and its identity. A repeat with the same configuration reuses the latest matching version. Serialize releases for this agent name. After a timeout, inspect the reported version before starting a different release. If Foundry retains an older version selector, point the hosted endpoint at the tested version before going live. The seed command manages two reserved `foundry-demo-*` documents in a dedicated `documents` index. Retrieve a known answer with “When does the help desk open?” All authorized UI users can query the entire index. [Agent release](release.py) · [Index seed](seed_index.py) · [Hosted agent versions](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/manage-hosted-agent)

## Enable the UI

1. Create or use a single-tenant Entra web application with the Web redirect URI `https://<prefix>-chat.azurewebsites.net/.auth/login/aad/callback`. Allow ID tokens for the sign-in flow. Require enterprise application assignment and assign only the intended users or groups. Create a client secret using your existing secret-management process, store its value in an Azure RBAC Key Vault and use its versionless HTTPS secret URI. The provisioned web identity must be able to reach that vault and read this specific secret. Configure network access accordingly. [App Service Entra authentication](https://learn.microsoft.com/en-us/azure/app-service/configure-authentication-provider-aad) · [Key Vault references](https://learn.microsoft.com/en-us/azure/app-service/app-service-key-vault-references)
2. Grant the foundation's `ui_principal_id` or `uiPrincipalId` **Key Vault Secrets User** at the secret's ARM scope. The hosted agent has a different service principal. Record the `agent_principal_id` from the registration command for its Search role.
3. For Terraform, add the following to your existing `terraform/terraform.tfvars`. For Bicep, set `agentPrincipalId` and `ui` using the same values with keys `clientId`, `secretUri` and `imageTag` in a copy of the parameter file. Keep the foundation prefix, region and model settings. Preview again using `terraform -chdir=terraform plan` or `az deployment group what-if --resource-group "$RG" --parameters <your-file>.bicepparam`, review changes, then apply the approved plan or group deployment.

```hcl
agent_principal_id = "<hosted-agent-instance-object-id>"
ui = {
  client_id  = "<Entra-web-app-client-id>"
  secret_uri = "https://<vault>.vault.azure.net/secrets/<login-secret>"
  image_tag  = "<tested-release-tag>"
}
```

4. Confirm Easy Auth and the Key Vault reference resolve. Open the site in a browser as an assigned user. Ask a seeded question, make a follow-up and check a second user's conversation separately. A new conversation discards the UI's previous handle. Each link to an earlier conversation expires locally when the single UI process restarts. Foundry retains its own records according to the service and tenant settings.
5. Observe Foundry audit logs, App Service container startup, quota and model latency. The source's Bing web grounding, Application Insights integration, private networking, automated ingestion and production operations are documented scope extensions. The checked-in path performs text retrieval against your supplied corpus. [Hosted session handling](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/manage-hosted-sessions) · [Architecture and limits](ARCHITECTURE.md)

## Optional conversation analytics

Add a scheduled, managed-identity worker to analyze recordings and search time-cited transcript passages. Terraform and Bicep can stage the private containers and index prerequisites before releasing a pinned worker image. [Post-call analytics and conversation search](conversation/README.md)

## Local validation

Use Terraform 1.13.5, Bicep CLI 0.49.2, Python 3.12 and a virtual environment. These checks use mock providers, Bicep snapshots, local HTTP and in-memory service fixtures.

```bash
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
bicep build bicep/main.bicep --stdout
bicep build-params bicep/main.bicepparam --stdout
python bicep/tests/validate.py --bicep bicep
python -m pip install -r agent/requirements.txt -r ui/requirements.txt
python -m unittest discover -s tests -p test_chat.py
python -m pip check
```

The workload tests call the actual Azure AI Projects/OpenAI client, Azure AI Search SDK, Flask endpoint and Microsoft's hosted Responses server. They cover grounding, prior messages, individual conversations, reset, invalid and anonymous requests, upstream errors and release replay. Service emulation supplies the data and model output. Both Linux/amd64 images built and ran locally. The agent returned a healthy readiness probe and a valid Responses rejection for an oversized input. The UI returned HTTP 401 anonymously and rendered for a simulated Easy Auth principal. [Application tests](tests/test_chat.py) · [Terraform plans](terraform/tests/chat.tftest.hcl) · [Bicep checks](bicep/tests/validate.py)

## Costs, existing environments and cleanup

The foundation creates billable model, Search and registry resources. Monitoring adds ingestion and retention. The UI stage adds a Basic App Service plan. Hosted agent sessions incur CPU and memory charges, including idle time, and model requests consume tokens. Choose a budget and quota for the real workload. The service-specific offer, billing, real Easy Auth tokens, role propagation and managed session continuity require Azure verification.

Use a separate resource group and unique names for this learning starter. Releasing a changed agent can change what the UI serves. Test the new version before switching traffic. Preserve required search content, logs and images. Delete the hosted agent or versions and active sessions through Foundry when the POC ends. Preview `terraform -chdir=terraform plan -destroy` before removing Terraform-managed resources with the original state. For Bicep, verify the dedicated group's contents, then remove the group. Incremental deployments retain earlier optional resources when parameters are omitted. Remove the external vault grant, secret and app registration only after confirming they were dedicated to the POC.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/basic-foundry-chat/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account), [avm/res/search/search-service 0.13.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/search/search-service/0.13.1/avm/res/search/search-service).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0), [avm-res-search-searchservice 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-search-searchservice/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $2.59 | $78.80 | $945.57 |
| Including example usage | $3.04 | $92.60 | $1,111.17 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
