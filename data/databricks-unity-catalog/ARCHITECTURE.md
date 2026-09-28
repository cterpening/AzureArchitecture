# Architecture: Azure Databricks Unity Catalog

## Design Decisions

### Premium SKU Requirement
Unity Catalog requires the **Premium SKU**. Standard SKU workspaces cannot be assigned to a Unity Catalog metastore.

### VNet Injection
Clusters are deployed inside the customer VNet (public and private subnets with Databricks delegation). Setting `no_public_ip = true` removes public IPs from all cluster VMs, routing control-plane traffic through the Databricks Secure Cluster Connectivity relay.

### NSG Association
Databricks requires both subnets to have an NSG associated before the workspace is provisioned. The NSG can be empty of rules — Databricks adds its required rules automatically.

### ADLS Gen2 for Unity Catalog
Unity Catalog stores all metadata and managed table data in an ADLS Gen2 filesystem. The hierarchical namespace (HNS) is mandatory.

## Component Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│ VNet (vnet-dbx-dev)                                              │
│                                                                  │
│  Public Subnet (snet-dbx-pub-dev)   ◄── NSG (nsg-dbx-dbx-dev)  │
│   delegation: Microsoft.Databricks/workspaces                    │
│                                                                  │
│  Private Subnet (snet-dbx-prv-dev)  ◄── NSG (nsg-dbx-dbx-dev)  │
│   delegation: Microsoft.Databricks/workspaces                    │
│                                                                  │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │ Databricks Workspace (dbw-dbx-dev)                      │    │
│  │  sku = premium   no_public_ip = true                    │    │
│  │  Secure Cluster Connectivity (SCC) relay                │    │
│  └─────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────┘

ADLS Gen2: stdbxdevuc
  └─ Filesystem: unity-catalog   (metastore root)
       ├─ /__unitystorage/         (managed table data)
       └─ /schemas/                (external location roots)
```

## Unity Catalog Hierarchy

```
Account
 └─ Metastore (1 per region)
     └─ Catalog
         └─ Schema (Database)
             ├─ Table (managed / external)
             ├─ View
             ├─ Function
             └─ Volume (files)
```

## Security Architecture

| Control | Implementation |
|---|---|
| Network isolation | VNet injection, no public IPs, NSG |
| Data access | Managed Identity via Access Connector (post-deploy) |
| Data governance | Unity Catalog — column-level security, row filters, audit |
| Encryption at rest | AES-256 platform-managed |
| Encryption in transit | TLS 1.2+ enforced on storage |
| CAF tagging | All 6 mandatory tags applied |

## Data Flow

1. User/job submits Spark query via Databricks UI or API.
2. Driver VM in public subnet contacts Databricks control plane via SCC relay.
3. Worker VMs in private subnet read/write data from ADLS Gen2.
4. Unity Catalog interceptsall data access, applying governance policies.
5. Audit logs stream to Log Analytics via diagnostic settings.

## High Availability

- Databricks control plane is multi-region HA (managed by Databricks).
- ADLS Gen2 is LRS by default; use ZRS/GRS for production.
- Use Delta Lake for ACID transactions and time-travel recovery.
