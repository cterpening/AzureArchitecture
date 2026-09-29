# Architecture — Azure CycleCloud

## Pattern
Dynamic HPC cluster lifecycle management with scheduler-aware auto-scaling.

## Key Design Decisions

1. **Storage locker** — shared storage for job scripts, inputs, outputs
2. **Separate subnets** — CycleCloud server and compute nodes isolated
3. **Auto-scaling** — nodes spun up/down per scheduler queue depth
4. **Spot VMs** — optional low-cost compute for fault-tolerant jobs
5. **Multi-cluster** — single CycleCloud instance manages multiple clusters
