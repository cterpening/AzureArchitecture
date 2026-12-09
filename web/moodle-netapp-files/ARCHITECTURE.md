# Moodle web tier and shared storage

Application Gateway terminates TLS and forwards requests to two private scale set instances. Both use the same public Moodle origin, database and filesystem. A course record and its file metadata live in MySQL. The uploaded bytes live in Moodle's content-addressed file store under the ANF-mounted data directory. Either node can serve that file after the uploading node stops. [Architecture Center reference](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/file-storage/moodle-azure-netapp-files)

```mermaid
flowchart LR
    Browser -->|HTTPS| Gateway["Existing Application Gateway"]
    Gateway -->|Private HTTP| Web["Two Moodle VMSS instances"]
    Web -->|MySQL with TLS hostname verification| DB["Private MySQL 8.4 Flexible Server"]
    DB -.->|Optional export of platform metrics| Workspace["Existing Log Analytics workspace"]
    Web -->|NFSv4.1, UID 33| Files["Azure NetApp Files moodledata volume"]
    Web -->|Managed identity, one secret| Vault["Existing Key Vault"]
    Gallery["Existing Compute Gallery image version"] -->|Preloaded immutable Moodle image| Web
```

| Owner | Responsibility |
| --- | --- |
| Cloud platform | Supplies the gateway backend pool, certificate, three subnets, their delegations, linked MySQL DNS zone, gallery image version, identity and secret read grant. Limits HTTP and NFS reachability. |
| Workload deployer | Creates the two instances, private database and NetApp account, pool and volume. Both languages use the same [node bootstrap](bootstrap.sh). The [Terraform inputs](terraform/variables.tf) and [Bicep entry](bicep/main.bicep) define the defaults. |
| Moodle operator | Creates the database login, initializes the volume, installs the site once, runs upgrades, monitors both backends, and tests a coordinated database-and-file restore. |

The Docker fixture verifies course and file continuity while one node is down. Production acceptance additionally checks the real mount from both web instances, private TLS and identity paths, gateway draining, cron and restore. See [setup, cost and acceptance steps](README.md) and the [CAF assessment](assessment/CAF_ASSESSMENT.md).
