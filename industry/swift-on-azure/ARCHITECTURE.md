# Architecture — SWIFT Connectivity on Azure

## Network Topology

```
┌─────────────────────────────────────────────┐
│  SWIFT VNet 10.20.0.0/16                    │
│                                             │
│  ┌─────────────────────┐                   │
│  │ Messaging Subnet    │ NSG: deny-all     │
│  │ 10.20.1.0/24        │ except port 443   │
│  │ Alliance Connect VM │ from VNet         │
│  └─────────────────────┘                   │
│                                             │
│  ┌─────────────────────┐                   │
│  │ HSM Subnet          │                   │
│  │ 10.20.2.0/28        │                   │
│  │ Dedicated HSM       │                   │
│  │ payShield10K        │                   │
│  └─────────────────────┘                   │
└─────────────────────────────────────────────┘
         │
         ▼ SWIFT GPI / SWIFTNet
  ┌──────────────────────┐
  │  Service Bus Premium │
  │  swift-inbound queue │
  │  swift-outbound queue│
  │  Duplicate detection │
  └──────────────────────┘
```

## SWIFT CSP-CSCF Controls

| Control | Implementation |
|---|---|
| Network isolation | Dedicated VNet, NSG deny-all default |
| HSM key management | Dedicated HSM (payShield10K) |
| Message confidentiality | Key Vault Premium + HSM keys |
| Audit logging | Service Bus OperationalLogs → Log Analytics |
| Data classification | All resources tagged `DataClassification: Confidential` |

## Security Notes

- SWIFT requires CSP-CSCF compliance attestation annually
- All traffic encrypted in transit (TLS 1.2+)
- Dedicated HSM not shared with any other workload
- Service Bus queues use duplicate detection (5-minute window) and 3-retry max

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags with `DataClassification: Confidential`.
