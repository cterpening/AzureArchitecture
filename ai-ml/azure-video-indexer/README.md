# Azure Video Indexer

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #182 — AI-powered video analysis with speech, faces, topics, and sentiment.


## Overview

Azure Video Indexer uses AI to extract insights from video and audio files: transcription, speaker identification, face detection, topic extraction, and sentiment analysis.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Video Indexer | `Microsoft.VideoIndexer/accounts` | Video AI |
| Media storage | `Microsoft.Storage/storageAccounts` | Standard StorageV2 for source and encoded media |
| Storage Blob Data Contributor | `Microsoft.Authorization/roleAssignments` | Grants the Video Indexer system-assigned identity access to media in the selected account |

Both templates create media storage by default. To use existing media, supply the full ARM ID of the account already linked to Video Indexer in Terraform's `existing_storage_account_id` or Bicep's `storageAccountId`. The deployer needs permission to assign the blob role on that account. Terraform can import an existing grant into `azurerm_role_assignment.media`. With Bicep, set `assignStorageRole=false` if the same identity already has that grant. [Microsoft's Video Indexer deployment](https://learn.microsoft.com/en-us/azure/azure-video-indexer/deploy-with-bicep)

Changing the connected storage account does not migrate media. Terraform destroy also deletes storage created by this starter. To keep a Terraform-managed account when switching it to the external-storage input, first transfer that account out of Terraform state. ARM incremental deployments retain storage after it is removed from the template. Allow time for the identity's role assignment to propagate before indexing.

## Terraform monitoring

Terraform sends the Video Indexer account's `Audit` and `IndexingLogs` categories to Log Analytics. Set `log_retention_days` to change the workspace retention (30 days by default). Set `enable_monitoring = false` to omit the workspace, supplementary identity and diagnostic setting. [Supported Video Indexer logs](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-logs/microsoft-videoindexer-accounts-logs)

## References

- [Azure Video Indexer overview](https://learn.microsoft.com/en-us/azure/azure-video-indexer/video-indexer-overview)

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Video Indexer exports its selected diagnostic logs without enabling a metric category. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.VideoIndexer/accounts.

**Terraform.** The original deploys Microsoft.VideoIndexer/accounts. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.03 | $168.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
