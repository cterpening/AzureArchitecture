# Architecture — Azure Load Balancer Internal

## Pattern
Private load balancing for backend tiers with no internet exposure.

## Topology

```
Client (10.0.2.x) ──▶ ILB (10.0.1.x dynamic)
                             │
                    ┌────────┴────────┐
                    ▼                 ▼
              VM1 :80            VM2 :80
              (backend pool)
```

## Key Design Decisions

1. **Standard SKU** — zone-redundant, required for HA ports
2. **Dynamic private IP** — allocated from backend subnet
3. **TCP health probe** on port 80 — 15s interval
4. **No public IP** — strictly internal traffic only
