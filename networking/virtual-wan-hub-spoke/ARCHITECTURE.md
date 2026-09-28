# Architecture — Virtual WAN Hub-and-Spoke at Scale

## Design Decisions

- **Standard tier** required for hub-to-hub routing and Azure Firewall integration (Basic only supports site-to-site VPN)
- **Default route table** used for simplicity — custom route tables can segment workloads
- **Firewall as optional** — adds cost but needed for zero-trust east-west inspection
- **branch-to-branch enabled** — allows S2S/ER branches to communicate without UDRs

## Topology

```
              Virtual WAN (Standard)
                     │
              Virtual Hub (primary)
              10.0.0.0/23
              /          \
    conn-workloada    conn-workloadb
        │                   │
  Workload-A VNet    Workload-B VNet
  10.1.0.0/24        10.2.0.0/24
```

## Routing

- All VNets associated with the default route table
- Label `default` propagates routes between all connected networks
- With Firewall enabled, a route `0.0.0.0/0 → Firewall` is added to secure internet egress

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
