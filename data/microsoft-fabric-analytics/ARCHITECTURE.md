# Federated access to a producer-owned Fabric data product

The producer owns an Azure Data Lake Storage Gen2 account and its `published` container. The consuming domain uses a lakehouse on purchased F capacity in the same Fabric tenant. OneLake exposes the files at a shortcut using the consumer workspace identity. The identity is read-only on the published container. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/guide/fabric/fabric-secure-federated-access) · [Deployment and access checks](README.md)

```mermaid
flowchart LR
  Publishers["Producer Entra group on publishing subnet"] -->|Upload with Entra identity| Storage["ADLS storage firewall"]
  Consumer["Authorized consumer"] -->|Lakehouse and OneLake permissions| Lakehouse["Domain lakehouse"]
  Lakehouse -->|Files/published_product| Shortcut["ADLS shortcut"]
  Shortcut -->|Workspace identity connection| Storage
  Storage -->|Blob data roles on published| Product["Published files"]
  Storage -->|Read, write and delete logs| Logs["Log Analytics"]
```

| Control | Implementation and ownership |
| --- | --- |
| Network | The dedicated product account accepts only the configured publishing subnet and the consuming Fabric workspace resource-instance rule. It uses the current Entra tenant and Microsoft’s zero-subscription workspace resource ID format. The public endpoint works through this allowlist and default deny. Broad trusted-services bypass, shared keys and anonymous blobs are disabled. |
| Producer | The producer security group has Storage Blob Data Contributor on the single `published` container. The producer owns approved content and the separate network path through the publishing subnet's Storage service endpoint. |
| Consumer | The Fabric workspace identity has Storage Blob Delegator at the account and Storage Blob Data Reader on `published`. The account grant permits obtaining a delegation key. The container role grants data reads. The identity and storage firewall must both authorize the request. The consuming domain owns downstream lakehouse access. |
| Publication | The shortcut operator runs a read-only preview before creating a shortcut through the Fabric REST API. The client requires the intended workspace identity, lakehouse and workspace-identity connection. The resource-instance rule restricts the storage path independently. |
| Operations | The source blob service sends read, write and delete events to the workspace when monitoring is enabled. Correlate telemetry with authorized and denied accesses in the chosen consumption engine. A storage audit record can identify the workspace identity while downstream Fabric audit evidence identifies the person accessing the product. |

The original companion storage, identity and capacity options remain available independently. Their access policies and resource ownership are described in the [starter guide](README.md). Azure deploys the storage, firewall rules and RBAC. Fabric owns workspace identity lifecycle, connections, items, domain administration and shortcut permissions. [Trusted workspace access](https://learn.microsoft.com/en-us/fabric/security/security-trusted-workspace-access) · [Azure Storage role definitions](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/storage)

Tenant administrators retain responsibility for Conditional Access, group membership, PIM and cross-tenant restrictions. A network-restricted Fabric workspace may require additional workspace-specific endpoints, private connectivity or outbound rules. Other architecture branches include same-tenant OneLake passthrough shortcuts, mirroring, confidential workspace isolation and semantic-model permissions. Validate each separately before using it with sensitive data. [Workspace identity](https://learn.microsoft.com/en-us/fabric/security/workspace-identity) · [OneLake shortcut security](https://learn.microsoft.com/en-us/fabric/onelake/onelake-shortcut-security)
