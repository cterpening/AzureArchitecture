# Architecture — Azure VMSS Autoscale

## Pattern
Elastic compute platform with CPU-based horizontal scaling.

## Key Design Decisions

1. **Scale out at 75% CPU** — add 1 instance (PT5M cooldown)
2. **Scale in at 25% CPU** — remove 1 instance (PT5M cooldown)
3. **Min=1, Max=10** — cost-bounded elastic range
4. **System identity** — for Key Vault and storage access
5. **Automatic upgrade policy** — rolling OS updates
