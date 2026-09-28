# Azure Communication Services — Unified Communications Pattern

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
cd integration/communication-services
terraform init
terraform fmt
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### Bicep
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
