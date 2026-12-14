# API Management and Event Grid webhook fanout

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

This single-region starter provisions a Developer-tier API Management gateway and a custom Event Grid topic. A fresh deployment creates zero webhook subscriptions. Supply one or two HTTPS handlers to receive events published to the topic. Terraform optionally creates a Log Analytics workspace and gateway diagnostic setting.

## Webhook inputs

| Stable slot | Terraform key in `webhook_urls` | Bicep secure parameter | Azure subscription name |
|---|---|---|---|
| First | `handler-1` | `handler1WebhookUrl` | `sub-handler-1-<environment>` |
| Second | `handler-2` | `handler2WebhookUrl` | `sub-handler-2-<environment>` |

Provision each handler before creating its subscription. Use an HTTPS webhook with a publicly trusted certificate that Azure Event Grid can reach. For Event Grid schema, the initial POST carries a `Microsoft.EventGrid.SubscriptionValidationEvent`. For synchronous validation, respond within 30 seconds with HTTP 200 and `{"validationResponse":"<received validationCode>"}`. For manual validation, return HTTP 200 and open the event's `validationUrl` within 10 minutes. Event delivery starts after validation succeeds. [Microsoft webhook validation](https://learn.microsoft.com/en-us/azure/event-grid/end-point-validation-event-grid-events-schema)

For Terraform, inject `TF_VAR_webhook_urls` from a secret store as a JSON object mapping the selected keys to their URLs. For example, a secret store entry for that environment variable can map only `handler-2` to the real callback URL. The values are sensitive. The public slot names identify instances in plans and state. Protect the backend and any saved plan, both of which can contain the original URLs. [Terraform sensitive data](https://developer.hashicorp.com/terraform/language/manage-sensitive-data)

For Bicep, omit unused parameters. For enabled handlers, pass an ARM parameter file referencing a Key Vault secret. The following entry belongs under `parameters` in the deployment parameter file. Supply the real vault ID and secret name. The vault and deployment principal need ARM template secret-reference access. [Use Key Vault secrets in deployments](https://learn.microsoft.com/en-us/azure/azure-resource-manager/templates/key-vault-parameter)

```json
{
  "handler2WebhookUrl": {
    "reference": {
      "keyVault": { "id": "/subscriptions/<subscription-id>/resourceGroups/<group>/providers/Microsoft.KeyVault/vaults/<vault>" },
      "secretName": "event-grid-handler-two"
    }
  }
}
```

## Existing subscriptions

Before the first Terraform plan after upgrading, supply the actual URL for **each existing slot you intend to keep**, including any query string. The `moved` blocks adopt the old `sub1` and `sub2` state entries at `webhook["handler-1"]` and `webhook["handler-2"]` respectively. The Azure names and topic scope are preserved. Omitting an existing slot plans its destruction. Review the plan before applying. Bicep incremental deployment keeps existing subscriptions omitted from a later deployment. Explicitly retire a handler when you intend to stop delivery. [ARM incremental deployment](https://learn.microsoft.com/en-us/azure/azure-resource-manager/templates/deployment-modes)

## Publishing

The gateway and topic are independently provisioned. To publish from an APIM operation, configure an API, an operation policy that sends valid events to the topic, authentication, and topic publishing permission. For example, a managed-identity publisher needs the EventGrid Data Sender role at the topic or an appropriate parent scope. The starter creates the gateway identity and leaves the API, publishing policy and role assignment to the application owner. An independently authorized publisher can also publish directly to the topic. [APIM send-request policy](https://learn.microsoft.com/en-us/azure/api-management/send-request-policy) · [Event Grid publisher authentication](https://learn.microsoft.com/en-us/azure/event-grid/authenticate-with-microsoft-entra-id)

## Local validation

From this directory, run the Terraform mock plans and Bicep contract tests. The Bicep tests use synthetic destinations and evaluate the compiled subscription conditions and URL expressions. Actual Event Grid validation requires your deployed handler.

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 5 mock plans run locally. The workload uses [avm-res-eventgrid-topic 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventgrid-topic/azurerm/0.2.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/apim-event-grid-fanout/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-grid/topic 0.10.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-grid/topic/0.10.0/avm/res/event-grid/topic). The module explicitly requires TLS 1.2 for publishers when the original starter leaves the minimum unspecified.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.58 | $48.03 | $576.41 |
| Including example usage | $2.05 | $62.37 | $748.49 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
