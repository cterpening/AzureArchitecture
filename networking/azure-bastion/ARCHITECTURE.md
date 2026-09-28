# Architecture: Azure Bastion

## Design Decisions

### Subnet Name Constraint
The subnet for Azure Bastion **must** be named exactly `AzureBastionSubnet`. This is a hard Azure platform requirement; no other name is accepted.

### No NSG on Bastion Subnet
Azure Bastion does not support an NSG on `AzureBastionSubnet`. Attempts to associate an NSG will fail or break connectivity. The VM subnet has its own NSG.

### Basic vs Standard SKU
Basic SKU is suitable for browser-based RDP/SSH. Standard SKU adds native RDP client support, file upload/download, and shareable links. Developer SKU is free during preview but limited to a single VNet and lacks file transfer.

### Public IP Requirement
Basic and Standard SKUs require a Standard Static Public IP. The Developer SKU (preview) does not need a Public IP — it connects via a shared Bastion resource.

## Component Diagram

```
Internet Browser (HTTPS 443)
   │
   ▼
Azure Bastion (bas-bastion-dev)
   │  Public IP: pip-bastion-bastion-dev
   │  Subnet: AzureBastionSubnet (10.30.0.0/26)
   │
   │  Internal RDP/SSH over private network
   ▼
VM Subnet (snet-vm-bastion-dev, 10.30.1.0/24)
   NSG: deny internet inbound
   └─ VM 1 (no public IP) ← RDP/SSH via Bastion
   └─ VM 2 (no public IP) ← RDP/SSH via Bastion
```

## Network Security

| Traffic | Allowed | Blocked |
|---|---|---|
| Internet → AzureBastionSubnet (443) | ✅ Browser sessions | |
| Internet → VM Subnet | | ❌ NSG deny-all |
| Bastion → VM Subnet (3389/22) | ✅ RDP/SSH | |
| VM → Internet | Controlled by NSG | |

## Security Architecture

| Control | Implementation |
|---|---|
| No public IPs on VMs | VMs connect only via Bastion |
| Session transport | HTTPS/TLS over port 443 |
| NSG isolation | VM subnet denies internet inbound |
| CAF tagging | All 6 mandatory tags applied |

## Session Audit

Enable diagnostic settings on the Bastion resource to stream session events to Log Analytics:

```bash
az monitor diagnostic-settings create \
  --name diag-bastion \
  --resource $(az network bastion show -n bas-bastion-dev -g rg-bastion-dev --query id -o tsv) \
  --workspace <log-analytics-workspace-id> \
  --logs '[{"category":"BastionAuditLogs","enabled":true}]'
```
