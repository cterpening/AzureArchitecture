# Architecture — Azure Managed Disks ZRS
## Overview
Premium ZRS managed disks synchronously replicate data across 3 availability zones. Unlike LRS (single datacenter) or ZRS snapshots, ZRS disks are designed for zone-redundant VM deployments where the disk must survive an AZ outage without failover.

## References
- [Managed Disks ZRS](https://learn.microsoft.com/en-us/azure/virtual-machines/disks-redundancy)
