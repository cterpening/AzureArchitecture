# Gateway request and telemetry paths

A client authenticates to the `azure-openai` API using its own APIM subscription key. The gateway matches the explicit chat operation, applies per-subscription request and token limits, and forwards the deployment path, API version and request body to Azure OpenAI. APIM replaces the backend `api-key` with the versionless Key Vault named value. The model account’s network access remains public in these templates. Direct calls with model credentials bypass the gateway's attribution and limits. [Shared gateway policy](gateway-policy.xml)

```mermaid
flowchart LR
    C[Client application] -->|Chat request and APIM subscription key| G[API Management]
    V[Key Vault] -->|Managed identity refreshes named value| G
    G -->|Chat request and backend API key| O[Azure OpenAI deployment]
    G -->|Gateway requests and LLM usage| W[Log Analytics workspace]
    O -->|Account audit logs and metrics| W
    W -->|Saved usage and health queries| A[Gateway operator]
```

The two limits measure different things. The request counter increments for successful responses. The token policy estimates prompt tokens for admission, uses backend usage when available and can return 429. Regional quota and backend throttling still apply. APIM rate limiting is distributed and is unsuitable as an exact accounting mechanism. [Token policy semantics](https://learn.microsoft.com/en-us/azure/api-management/llm-token-limit-policy)

## External tenant authentication

```mermaid
flowchart LR
    Client["Federated workload"] -->|Signed assertion| Tenant["Client tenant"]
    Tenant -->|Gateway audience and application role| Client
    Client -->|Bearer token| API["APIM external Entra API"]
    API -->|APIM managed identity in resource tenant| OpenAI["Primary Azure OpenAI deployment"]
```

The external route binds the tenant, audience, client ID, app-only token type and application role before forwarding. The gateway replaces inbound credentials with an inference token for its own identity. Keep policy editing and the API's app role assignments restricted to their respective owners. [Setup, local checks and adoption](EXTERNAL_AUTH.md)

## Per-subscription deployment routing

```mermaid
flowchart LR
    Clients["Chat clients using the primary public alias"] -->|Subscription key| Gate["APIM authenticates and checks the alias"]
    Gate -->|Default and staged traffic| Primary["gpt-4o deployment"]
    Gate -->|Selected subscription when enabled| Candidate["chat-candidate deployment"]
```

The operation policy inherits the API-level limits and backend authentication. It checks the requested deployment ID, identifies the canary from the authenticated APIM subscription and preserves the API version during the candidate rewrite. Both deployments occupy one Regional Standard model account. The optional external-tenant API retains its fixed primary route. [Rollout and rollback](MODEL_ROUTING.md)

## Collection and attribution

The APIM diagnostic export delivers resource-specific gateway request logs and language-model usage records to one Log Analytics workspace. The API-level Azure Monitor logger samples 100 percent of requests. General HTTP body capture is zero on the frontend and the backend. No general HTTP headers are selected. The query-string subscription key is masked and full client IP logging is disabled for this API diagnostic. The default LLM diagnostic activates token metadata and omits prompt/completion capture settings. In an existing tenant, inspect inherited policies and independently managed loggers for any additional collection.

The usage query takes one token-bearing record per gateway, correlation ID and backend request ID, then joins the APIM subscription from the gateway request record. This avoids counting message fragments as independent metered calls. The query exposes missing or zero token usage separately. Shared client keys, failed or interrupted streams, missing log rows and traffic that bypasses the proxy limit attribution. The health query uses gateway records so requests rejected before reaching the model are included. [Gateway request schema](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/apimanagementgatewaylogs) · [Language-model log schema](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/apimanagementgatewayllmlog)

When explicitly enabled, the LLM diagnostic permits message capture up to 4,096 bytes in each direction. General HTTP bodies stay disabled. Treat the resulting workspace as sensitive. The existing Application Insights component is workspace-based; these saved queries read Azure Monitor’s APIM tables. The OpenAI account separately exports Audit and AllMetrics. No price book, prompt-processing pipeline, immutable archive, per-user authentication or public-network isolation is included.

## Adopting existing monitoring

Use the existing provider identity, subscription and workspace when reviewing these IDs. In the examples, set `APIM_ID` and `WORKSPACE_ID` to full Azure resource IDs. Inspect a plan after import. Only import a resource that actually exists and whose ownership you intend to transfer.

```sh
terraform -chdir=terraform import -var-file=terraform.tfvars 'azapi_resource.monitor_logger[0]' \
  "$APIM_ID/loggers/azuremonitor?api-version=2024-05-01"
terraform -chdir=terraform import -var-file=terraform.tfvars 'azapi_resource.llm_diagnostic[0]' \
  "$APIM_ID/apis/azure-openai/diagnostics/azuremonitor?api-version=2025-03-01-preview"
terraform -chdir=terraform import -var-file=terraform.tfvars azurerm_api_management_api_operation.chat \
  "$APIM_ID/apis/azure-openai/operations/chatcompletions_create"
terraform -chdir=terraform import -var-file=terraform.tfvars 'azurerm_log_analytics_saved_search.gateway["usage"]' \
  "$WORKSPACE_ID/savedSearches/openai-usage"
```

The second saved search uses the map key `gateway-health` and Azure name `openai-gateway-health`. The existing Terraform API, API policy, APIM diagnostic setting and Key Vault secret retain their previous state addresses. Bicep's new secret and named value use `openai-api-key`; deploying them overwrites any same-named values with the selected model account's key. Resolve competing owners before deployment. Where an existing APIM-level Azure Monitor logger serves other APIs, review those consumers before changing or deleting that logger. [AzAPI 1.x import format](https://registry.terraform.io/providers/azure/azapi/1.15.0/docs/resources/azapi_resource#import)
