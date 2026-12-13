# Azure Communication Services — Unified Communications Pattern

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview
Azure Communication Services (ACS) provides SMS, email, voice/video calling, and chat capabilities through a single platform-as-a-service offering. This pattern deploys the full ACS stack with email domain management, storage for call recordings, and Event Grid integration for event-driven workflows.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│  Azure Communication Services (global)                          │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │  SMS / Chat / PSTN Voice / Video Calling                  │  │
│  │  Primary Connection String (sensitive output)             │  │
│  └───────────────────────────────────────────────────────────┘  │
│                         │ Events                                │
│                    Event Grid System Topic                      │
└─────────────────────────────────────────────────────────────────┘

┌──────────────────────────────┐   ┌──────────────────────────────┐
│  Email Communication Service │   │  Storage Account (LRS)        │
│  AzureManagedDomain          │   │  Call Recording / Files       │
│  @<guid>.azurecomm.net       │   │  System-assigned Identity     │
└──────────────────────────────┘   └──────────────────────────────┘

                    Log Analytics Workspace
                    (ACS diagnostic logs)
```

## Components

| Resource | Purpose |
|---|---|
| Communication Service | Core ACS resource (SMS, voice, chat) |
| Email Service | Transactional email via ACS |
| Email Domain (AzureManaged) | Pre-verified `@<guid>.azurecomm.net` sender |
| Storage Account | Call recording blobs, file sharing |
| Event Grid System Topic | ACS event subscriptions (incoming SMS, call started, etc.) |
| Log Analytics Workspace | Diagnostic log aggregation |

## CAF Naming
- Communication Service: `acs-acs-<env>`
- Email Service: `email-acs-<env>`
- Storage: `stacs<env>acs`
- Event Grid Topic: `evgt-acs-<env>-acs`
- Log Analytics: `law-acs-<env>`

## Deployment

### Terraform
```bash
cd integration/communication-services/terraform
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep

Run this example from the starter folder containing this README.
```bash
az deployment group create \
  --resource-group rg-acs-prod \
  --template-file bicep/main.bicep \
  --parameters environment=prod
```

## Post-Deploy: Link Email Domain to Communication Service
```bash
az communication email-service domain link-acs \
  --resource-group rg-acs-prod \
  --email-service-name email-acs-prod \
  --domain-name AzureManagedDomain \
  --linked-domain-resource-id <acs-resource-id>
```

## Tags Applied
| Tag | Value |
|---|---|
| Environment | prod |
| Workload | communication-services |
| ManagedBy | Terraform / Bicep |
| Owner | platform-team@example.com |
| CostCenter | CC-COMM-001 |
| DataClassification | Internal |

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-communication-emailservice 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-communication-emailservice/azurerm/0.4.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/communication-services/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/communication/communication-service 0.6.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/communication/communication-service/0.6.0/avm/res/communication/communication-service).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.03 | $168.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
