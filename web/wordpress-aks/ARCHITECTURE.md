# WordPress on AKS topology and ownership

Application owners install WordPress on an existing private AKS platform. The Azure deployment provisions the site's database and workload identity. The Kubernetes deployment provides the web pods, volume claim and secret mounts. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/infrastructure/wordpress-container)

```mermaid
flowchart LR
    Operator["Operator with Kubernetes access"] -->|"First install via kubectl exec"| Pod
    Client["Private HTTPS client"] --> Ingress["Existing internal ingress controller"]
    Ingress -->|"Namespace allowed by NetworkPolicy"| Service["WordPress ClusterIP"]
    Service --> Pod["WordPress pods"]
    Pod -->|"TLS and private DNS"| MySQL["MySQL private endpoint and wordpress database"]
    Pod -->|"Shared uploads via Trident CSI"| ANF["Azure NetApp Files NFS volume"]
    Pod -->|"Projected service account token"| CSI["Azure Key Vault CSI provider"]
    CSI -->|"Federated identity, secret-level grants"| KV["Existing Key Vault"]
```

| Owner | Resources and checks |
| --- | --- |
| Platform team | Operates AKS, the OIDC issuer and workload identity webhook, network policy enforcement, CSI drivers, ANF backend and capacity, private connectivity to Key Vault, and the internal ingress controller. Supplies a private endpoint subnet, DNS routing and an existing DNS zone when the VNet already uses one. |
| Azure workload deployer | Deploys the private MySQL server, database and endpoint. Links a new DNS zone or registers the endpoint in the supplied zone. Creates the site identity, federated credential and two vault-secret read grants. Selects backup retention, standby and monitoring settings. [Terraform](terraform/main.tf) · [Bicep](bicep/main.bicep) |
| Site operator | Seeds the database login, renders the Kubernetes objects from the Azure outputs, installs the owner account over Kubernetes exec, then enables TLS ingress. Manages the image, WordPress updates, media backups, DNS hostname and TLS certificate. [Setup and recovery](README.md) |

The initial deployment admits no pod ingress under an enforcing network policy. Publishing adds a host rule for an existing TLS ingress and permits its controller namespace to reach WordPress. Azure Front Door Premium, WAF, the Private Link service for an external edge, and Redis belong to the wider reference architecture and require separate platform configuration.

For recovery, restore the database and ANF uploads from matching recovery points into a separate environment. Verify an existing post, its uploaded media, and the owner login before directing traffic to the recovered site.
