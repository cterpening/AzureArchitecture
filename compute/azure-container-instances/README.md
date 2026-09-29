# Azure Container Instances

Pattern #190 — Serverless containers on demand with Azure Container Instances.

## Overview

Azure Container Instances provides the fastest and simplest way to run containers in Azure without managing VMs. This pattern deploys a single container group with a public IP and system-assigned managed identity.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Container Group | `Microsoft.ContainerInstance/containerGroups` | Container runtime |

## References

- [Azure Container Instances overview](https://learn.microsoft.com/en-us/azure/container-instances/container-instances-overview)
