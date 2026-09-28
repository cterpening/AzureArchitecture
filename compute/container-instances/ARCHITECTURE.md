# Architecture Notes: Azure Container Instances

## Design Decisions

### VNet Injection

ACI subnet delegation allows containers to receive private IPs in the VNet, enabling:
- Access to private resources (SQL, Storage with private endpoints, Key Vault)
- NSG enforcement on container traffic
- No public IP exposure

The subnet must be exclusively delegated to `Microsoft.ContainerInstance/containerGroups`.

### MSI for ACR Pull

User-assigned MSI with `AcrPull` role replaces ACR admin credentials. The `imageRegistryCredentials` block on the container group references the MSI ID directly — no username/password needed. This is the recommended pattern since ACR admin is a shared credential that can't be scoped.

### Restart Policies

| Policy | Use case |
|---|---|
| `Always` | Long-running services (web servers, daemons) |
| `OnFailure` | Web workloads that should restart on crash |
| `Never` | One-shot jobs, init containers, batch tasks |

### Multi-Container Groups

Multiple containers in one group share:
- The same lifecycle (start/stop together)
- The same VNet IP and DNS entry
- Ephemeral volumes (emptyDir)

Use this for sidecar patterns: log shipper, Envoy proxy, init container.

### Limitations vs AKS / Container Apps

- No horizontal pod autoscaling (manual scale by re-deploying with more groups)
- No persistent volumes (use Azure Files mount for stateful data)
- No service mesh
- Max 4 vCPU / 16 GB RAM per container group (Standard)
- GPU containers available in limited regions

## Security Hardening

- [ ] Replace `environmentVariables` with `secureEnvironmentVariables` for any secret values
- [ ] Mount Key Vault secrets as files via `azurerm_container_group` `volume` + `secret` block
- [ ] Add NSG to ACI subnet restricting inbound to internal CIDR only
- [ ] Enable Microsoft Defender for Containers

## References

- [ACI VNet integration](https://learn.microsoft.com/en-us/azure/container-instances/container-instances-vnet)
- [MSI for ACR auth](https://learn.microsoft.com/en-us/azure/container-instances/using-azure-container-registry-mi)
- [Multi-container groups](https://learn.microsoft.com/en-us/azure/container-instances/container-instances-multi-container-group)
