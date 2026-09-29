# Architecture — Azure HPC Cache

## Pattern
Low-latency NFS caching layer between on-premises storage and HPC compute nodes.

## Key Design Decisions

1. **Standard_2G SKU** — up to 2 GB/s aggregate read throughput
2. **3TB cache size** — adjust based on working set size
3. **Dedicated subnet** — HPC Cache requires an exclusive /24 subnet
4. **NFS storage targets** — point to on-premises or Azure Blob NFS targets
