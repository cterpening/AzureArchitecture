# Architecture — Azure Private DNS Resolver

## Pattern
Hybrid DNS resolution without custom DNS VMs using managed resolver endpoints.

## Key Design Decisions

1. **Inbound endpoint** — on-prem DNS servers forward Azure private zone queries here
2. **Outbound endpoint** — Azure workloads use forwarding rules to reach on-prem DNS
3. **/28 subnets** — minimum delegated subnet size for resolver endpoints
4. **No DNS VMs** — fully managed; no patching or VM ops
