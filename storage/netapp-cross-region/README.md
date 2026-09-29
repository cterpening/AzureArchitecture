# Azure NetApp Files Cross-Region Replication

Pattern #256 — Deploy ANF accounts and Premium capacity pools in two regions for cross-region replication (CRR) of NFS volumes.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` × 2 | Primary and secondary region containers |
| `azurerm_netapp_account` × 2 | ANF accounts in each region |
| `azurerm_netapp_pool` × 2 | Premium 4 TiB capacity pools |

## Notes
- CRR volumes (azurerm_netapp_volume with `data_protection_replication`) added post-deployment
- Premium tier: < 1 ms latency, 64 MiB/s per TiB throughput
- CRR supports async replication (10/30/60 min RPO options)
