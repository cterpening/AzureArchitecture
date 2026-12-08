# Azure HDInsight

Pattern #188 — Managed Hadoop/Spark clusters for big data processing with Azure HDInsight.

## Overview

Azure HDInsight is a managed cloud service for open-source analytics frameworks. This pattern deploys an HDInsight Hadoop 3.1 cluster with ADLS Gen2 storage.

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
