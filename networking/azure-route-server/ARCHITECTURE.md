# Architecture — Azure Route Server

## Pattern
BGP-based dynamic route exchange between NVAs and Azure VNet fabric.

## Key Design Decisions

1. **RouteServerSubnet /27** — minimum required size
2. **Branch-to-branch traffic** enabled for transitive routing
3. **BGP peering** — NVA advertises routes, Azure routes traffic
4. **No SNAT** — Route Server is transparent; packets flow NVA→destination directly
