# Architecture: Azure Communication Services

## Pattern Reference

- **Source**: [Azure Communication Services overview](https://learn.microsoft.com/en-us/azure/communication-services/overview)
- **Category**: Integration / Communication
- **Pattern ID**: #41

## Components

| Resource | Purpose | Notes |
|----------|---------|-------|
| Azure Communication Services | Unified comms APIs (SMS, voice, video, chat) | Global resource |
| Azure Email Communication Services | Transactional email send | Global resource |
| Log Analytics Workspace | Supporting diagnostics | Regional |

## Communication Channels

| Channel | API / SDK |
|---------|-----------|
| SMS | `CommunicationIdentityClient`, phone number provisioning |
| Voice / Video | Azure Communication Calling SDK |
| Chat | Azure Communication Chat SDK |
| Email | Email Communication Services SDK |
| Push Notifications | Azure Notification Hub integration |

## Security Design

- **Connection Strings**: Stored in Key Vault (not hardcoded); Terraform outputs marked `sensitive = true`
- **Managed Identity**: ACS supports user-assigned managed identity for Key Vault access
- **RBAC**: `Contributor` role required to manage phone numbers and domains
- **Network**: ACS endpoints are public — private connectivity is handled at the SDK/TLS layer
- **Data Residency**: `dataLocation = "United States"` (can be changed to EU for GDPR compliance)

## Observability

- ACS emits diagnostic logs via Azure Monitor Event Grid integration
- Log Analytics workspace available for operational log correlation

## CAF Tag Mapping

| Tag | Value |
|-----|-------|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |

## Important: Global Resource Location

ACS and Email Communication Services must be deployed with `location = "global"` (Terraform: `data_location` governs data residency, not the resource location property). Log Analytics and other supporting resources use the regional `location` variable.
