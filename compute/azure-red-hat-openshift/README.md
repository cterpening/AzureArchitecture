# Azure Red Hat OpenShift

> **Source**: [Azure Architecture Center — ARO reference architecture](https://learn.microsoft.com/en-us/azure/openshift/intro-openshift)
> **Category**: Compute
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

Deploys **Azure Red Hat OpenShift (ARO)** — a fully managed OpenShift 4.x cluster with master nodes on Standard_D8s_v3 and configurable worker nodes in a dedicated VNet.

> **Note**: ARO provisioning takes 30–45 minutes. Requires a Red Hat pull secret from cloud.redhat.com.

## Resources

- ARO cluster (OpenShift 4.13, public API + ingress)
- VNet with master (/23) and worker (/23) subnets
- Log Analytics Workspace

## CAF Compliance

- **Naming**: `aro-`, `vnet-`, `log-`
- **Tags**: 6 mandatory (DataClassification=Confidential)
- **Network**: Private Link service policies disabled on master subnet

## Deployment

```bash
cd compute/azure-red-hat-openshift
terraform init && terraform apply
```

## References

- [ARO documentation](https://learn.microsoft.com/en-us/azure/openshift/)
- [ARO networking](https://learn.microsoft.com/en-us/azure/openshift/concepts-networking)

---
*Made with IBM Bob — Azure Architecture Accelerator*
