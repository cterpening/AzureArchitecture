# Azure HDInsight

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #188 — Managed Hadoop/Spark clusters for big data processing with Azure HDInsight.

## Overview

Azure HDInsight is a managed cloud service for open-source analytics frameworks. This pattern deploys an HDInsight 5.1 cluster running Hadoop 3.3 with ADLS Gen2 storage.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| ADLS Gen2 | `Microsoft.Storage/storageAccounts` | Cluster storage |
| HDInsight Cluster | `Microsoft.HDInsight/clusters` | Hadoop processing |

## References

- [Azure HDInsight overview](https://learn.microsoft.com/en-us/azure/hdinsight/hdinsight-overview)

## Terraform credentials

Inject `TF_VAR_gateway_password`, `TF_VAR_node_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Existing clusters

Microsoft retired HDInsight 4.0 on March 31, 2025. Provision the replacement separately, migrate jobs and data dependencies, and validate the new cluster before retiring the old one. Head and worker nodes default to four-vCPU E4a v4 instances. Set `head_node_vm_size` and `worker_node_vm_size` for regional availability and workload capacity. [HDInsight retirement guidance](https://learn.microsoft.com/en-us/azure/hdinsight/hdinsight-component-retirements-and-action-required) and [Cluster migration procedure](https://learn.microsoft.com/en-us/azure/hdinsight/hdinsight-upgrade-cluster)

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Check the parent storage account ARM ID for each container in the plan. HDInsight uses the container’s Blob URL and TLS 1.2. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Bicep.** The original Bicep entry point does not deploy Microsoft.HDInsight/clusters.

**Terraform.** The original deploys Microsoft.HDInsight/clusters. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $13.98 | $167.81 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
