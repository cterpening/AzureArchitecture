# Azure VMware Solution (AVS)

## Summary

Implements the [Azure VMware Solution](https://learn.microsoft.com/en-us/azure/azure-vmware/introduction) hybrid pattern — a fully managed VMware SDDC (vSphere, vSAN, NSX-T) running as a first-party Azure service. Supports VMware workload lift-and-shift with native Azure integration.

> ⚠️ **Hardware Prerequisites**: AVS requires dedicated AV36 or AV36P bare-metal hosts. Quota approval is required before deployment. Provisioning takes approximately 4 hours. This pattern **validates correctly** but **cannot be applied in a standard sandbox subscription** without quota.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-vmware-solution-foundation-landing-zone>
- **Article Title**: Azure VMware Solution foundation and landing zone

## Category

`hybrid`

## Status

✅ implemented

## Architecture Overview

- **AVS Private Cloud** — vSphere cluster, vSAN storage, NSX-T networking, HCX for migration
- **Management Cluster** — minimum 3 AV36 hosts (dedicated bare-metal)
- **Network block** — /22 CIDR allocated for AVS management network (non-overlapping with on-premises)
- **ExpressRoute Authorization** — connects AVS to on-premises and Azure VNet via ExpressRoute circuit
- **Log Analytics** — AVS monitoring integration

## Prerequisites

1. Request AVS quota: `az vm quota request` or Azure Portal
2. Register `Microsoft.AVS` resource provider
3. Select a region with AVS availability: East US, West Europe, Australia East, etc.
4. Prepare a non-overlapping /22 CIDR block for the management network

## Usage — Terraform

```bash
cd hybrid/azure-vmware-solution
terraform init
terraform plan \
  -var="project_name=myavs" \
  -var="environment=prod" \
  -var="network_subnet_cidr=192.168.48.0/22"
terraform apply \
  -var="project_name=myavs" \
  -var="environment=prod" \
  -var="network_subnet_cidr=192.168.48.0/22"
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `avs_sku` | `av36` | AV36 or AV36P host SKU |
| `management_cluster_size` | `3` | Min 3 hosts |
| `network_subnet_cidr` | `192.168.48.0/22` | Must not overlap on-prem |

## Cost Considerations

- AV36 host: ~$8,000–$11,000/month per host
- Minimum 3-host cluster: ~$24,000–$33,000/month
- Reserved 1-year pricing provides ~40% discount

## Known Gaps

- VNet Gateway for ExpressRoute connectivity not included
- HCX (VMware Hybrid Cloud Extension) not configured
- NSX-T network segments not defined
- Azure AD integration for vCenter SSO not configured
