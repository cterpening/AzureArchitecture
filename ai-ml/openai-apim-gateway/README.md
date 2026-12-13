# Monitor Azure OpenAI usage through API Management

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The `ai-ml` catalog entry records passing local Terraform and Bicep checks for the chat route, policy and telemetry configuration. Azure sandbox deployment and live log delivery are unverified.

This starter publishes one subscription-protected Azure OpenAI chat operation. API Management records the calling APIM subscription; the model backend supplies the deployment, model and token counts. Two saved Kusto queries attribute metered usage and identify throttling. Prompts and completions are excluded by default.

It implements the single-gateway, single-OpenAI-account usage and optional audit paths from Microsoft's advanced gateway monitoring guide. Private endpoints, multiple backends, cross-workspace aggregation, charge rates, invoice reconciliation and model evaluation pipelines are outside this starter. [Microsoft architecture guide](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway-monitoring) · [Implementation details](ARCHITECTURE.md)

The opt-in [external Entra authentication variant](EXTERNAL_AUTH.md) adds a separate route for an application in a designated tenant. APIM validates its token and uses a managed identity for inference.

The [optional model routing variant](MODEL_ROUTING.md) stages a second regional deployment and selects it for one APIM subscription. The public chat URL stays the same during promotion and rollback.

## Deployed behavior

| Setting | Enabled behavior |
| --- | --- |
| Gateway | Developer-tier APIM by default, `POST /openai/deployments/{deployment-id}/chat/completions`, HTTPS and an APIM subscription required. The shared policy counts up to 60 successful calls per minute per subscription and enforces a configurable token budget, 10,000 TPM by default. It returns `x-remaining-tokens`. |
| Backend authentication | APIM's managed identity reads a versionless Key Vault named value. The policy injects the backend API key and removes the caller’s subscription key before forwarding. Each implementation creates the secret and its access grant. |
| Monitoring, default on | A workspace, Application Insights component, backend audit logs/metrics, APIM resource-specific `GatewayLogs` and `GatewayLlmLogs`, a per-API Azure Monitor diagnostic, and two workspace saved searches. The queries use the workspace tables directly. |
| Message auditing, default off | `capture_message_content` / `captureMessageContent` allows up to 4,096 bytes each of LLM prompt and completion messages when monitoring is enabled. General HTTP request and response bodies and header allowlists remain empty. |
| Monitoring off | A fresh deployment includes the functioning gateway, model and Key Vault, without this starter's monitoring resources. An existing Bicep deployment requires explicit cleanup as described below. |

The existing model deployment remains `gpt-4o` version `2024-11-20`, Regional Standard, 30K TPM by default. Check the selected subscription's region, quota, model lifecycle and capacity before previewing. The remaining applicable public-cloud offerings have a published April 14, 2027 retirement. [Region availability](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure-region-availability?pivots=standard) · [Model retirement schedule](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule)

## Validate and preview

The native test suite requires Terraform 1.11 or later. Eight mock plans passed with Terraform 1.13.5, AzureRM 5.16.0, AzAPI 2.14.0 and Random 3.9.1. The Bicep checks used version 0.49.2. Both suites exercise metadata-only logging, bounded content capture and monitoring off. Bicep validates the compiled resources, backend-secret dependencies and shared XML. Offline checks do not establish model quota, actual log delivery, RBAC propagation or cloud policy execution.

From this directory:

```sh
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
```

For an authenticated preview, use an Azure subscription with model access and registered API Management, Cognitive Services, Key Vault, Operational Insights and Insights providers. Deployment needs resource-management permissions, role-assignment rights and permission to set the backend key in Key Vault. The Terraform deployer receives the existing Key Vault Secrets Officer assignment. Restrict the Terraform state and its backups because the existing backend key and sensitive output are recorded there. Key Vault purge protection is enabled.

Use one IaC implementation for a given gateway. Terraform creates `rg-openai-apim-gateway-<environment>` and Bicep targets the resource group you supply. Use a dedicated group for the lab. Review `resource_suffix` / `resourceSuffix` for globally unique resource names, override sample contact information and confirm the APIM tier supports the rate-limit policy. APIM Developer capacity is billable while idle. Model tokens, telemetry ingestion, retention and secret operations can also incur charges.

```sh
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=terraform plan

# Bicep alternative, against an existing dedicated resource group
az deployment group what-if --resource-group "$RG" \
  --template-file bicep/main.bicep --parameters @bicep/parameters.example.json
```

Terraform files are [main.tf](terraform/main.tf), [gateway resources](terraform/openai-apim-gateway.tf), [gateway monitoring](terraform/gateway-monitoring.tf) and [sample inputs](terraform/terraform.tfvars.example). Bicep files are [main.bicep](bicep/main.bicep) and [sample parameters](bicep/parameters.example.json).

## Exercise the route after an authorized deployment

Give each application its own APIM subscription scoped to the `azure-openai` API, and distribute its subscription key through your secret-management process. Reusing one master key collapses client attribution. Set `APIM_GATEWAY_URL` from the deployment output, and supply `APIM_SUBSCRIPTION_KEY` from that application's secure environment.

```sh
curl --fail-with-body -i \
  "${APIM_GATEWAY_URL%/}/openai/deployments/gpt-4o/chat/completions?api-version=2024-10-21" \
  -H "Ocp-Apim-Subscription-Key: $APIM_SUBSCRIPTION_KEY" \
  -H 'Content-Type: application/json' \
  --data '{"messages":[{"role":"user","content":"Reply with the word ready."}],"max_tokens":8,"stream":false}'
```

After a successful response and ingestion delay, open the deployed workspace's Logs view and run the saved searches under **OpenAI gateway**.

- [Token usage by APIM subscription and model](queries/usage.kql) groups backend calls, input/output tokens and unmetered calls per hour. Use a controlled subscription-to-owner mapping and effective model prices for cost estimates. Token totals can be absent, especially for interrupted streams. Direct backend calls and unmatched gateway records are excluded.
- [Gateway throttling and latency](queries/gateway-health.kql) shows gateway 429 responses, backend 429 responses, 5xx counts and p95 latency in 15-minute windows. Compare the two 429 counts to investigate the subscription limit or backend capacity.

For content auditing, restrict workspace access and approve the retention period before opting in. The separate LLM message controls can persist user or model content. Disabling them stops new collection after configuration propagation. Existing records remain subject to workspace retention. [Azure Monitor LLM logging](https://learn.microsoft.com/en-us/azure/api-management/api-management-howto-llm-logs)

## Adopt or remove

The Terraform changes preserve existing resource addresses, the API's `/openai` prefix, the model deployment name, and the sensitive legacy key output. Existing subscriptions to the same API remain applicable. The gateway now registers and manages the chat operation and replaces its API-scoped policy. Review local policy customizations first. The APIM named value switches to the versionless Key Vault secret URI; its managed identity grant must propagate before APIM can resolve it. On an RBAC propagation error, allow the assignment to propagate and rerun the same deployment.

Before applying against an existing APIM, inventory its operations, named values, Azure Monitor logger, per-API diagnostics and workspace saved searches. Adopt matching resources into Terraform state, or resolve name and route conflicts before applying. An existing operation with this method and URL under another operation ID must be reconciled first. Bicep updates existing resources of the same name. [Resource IDs and adoption examples](ARCHITECTURE.md#adopting-existing-monitoring)

APIM's diagnostic table destination changes from the legacy `AzureDiagnostics` table to resource-specific tables. Older records remain in their original table. Review dependent dashboards and queries at cutover. Account key rotation still requires updating the Key Vault secret and allowing APIM's named-value cache to refresh.

Terraform plans removal of its monitoring resources when monitoring is disabled, including the workspace that holds the history. Export or retain required evidence before approving that change. In Bicep incremental mode, a false resource condition omits future deployment and leaves existing resources in place. To turn off an existing audit, first redeploy with monitoring enabled and `captureMessageContent=false`, then verify the API diagnostic's `largeLanguageModel` settings. To stop this starter’s exports, remove its API diagnostic and service diagnostic settings explicitly, preserving any required history and shared loggers. For complete teardown, review `terraform -chdir=terraform plan -destroy` before `terraform -chdir=terraform destroy`, or delete a dedicated Bicep resource group after verifying its contents.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-cognitiveservices-account 0.14.0](https://registry.terraform.io/modules/Azure/avm-res-cognitiveservices-account/azurerm/0.14.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/openai-apim-gateway/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/cognitive-services/account 0.19.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/cognitive-services/account/0.19.3/avm/res/cognitive-services/account).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus, eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.58 | $48.03 | $576.41 |
| Including example usage | $2.21 | $67.36 | $808.37 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
