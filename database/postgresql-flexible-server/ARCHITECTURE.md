# Architecture Notes: Azure Database for PostgreSQL Flexible Server

## Design Decisions

### Flexible Server vs Single Server

Single Server is retired (March 2025). Flexible Server is the current and future path, providing:
- Configurable maintenance windows
- Zone-redundant and same-zone HA
- Burstable compute tiers (cost-efficient for dev/test)
- Private VNet integration via subnet delegation (not just VNet service endpoints)

### VNet Integration via Subnet Delegation

Unlike Single Server which used VNet service endpoints, Flexible Server uses **subnet delegation**. The subnet must be delegated exclusively to `Microsoft.DBforPostgreSQL/flexibleServers` — no other resource types can be placed in this subnet.

A **private DNS zone** (`{name}.private.postgres.database.azure.com`) is required for the VNet-integrated server to resolve its FQDN. The DNS zone is linked to the VNet with `registrationEnabled = false` (the server registers its own record automatically).

### Password Management

```
Terraform random_password.pg_admin  →  azurerm_key_vault_secret.pg_admin_password
                                              ↑
                              Key Vault (RBAC: KV Administrator for deployer)
                                              ↓
                              Application reads at runtime via:
                                - Key Vault secret reference (App Service)
                                - Secrets Store CSI Driver (AKS)
                                - Azure SDK (DefaultAzureCredential)
```

The password is never in Terraform state in cleartext if a remote backend with encryption is used (e.g., Azure Blob Storage with CMK).

### High Availability Options

| Mode | RTO | Zone protection | Cost impact |
|---|---|---|---|
| `Disabled` | Manual failover only | No | Baseline |
| `SameZone` | ~30s | No (same AZ) | +100% compute |
| `ZoneRedundant` | ~60s | Yes (cross-AZ) | +100% compute |

Zone-redundant HA uses a hot standby in zone 2 (primary in zone 1) with synchronous replication. Failover is automatic.

### Server Configurations

Audit-relevant parameters enabled:

| Parameter | Value | Purpose |
|---|---|---|
| `ssl_min_protocol_version` | `TLSv1.2` | Enforce TLS 1.2 minimum |
| `log_connections` | `on` | Log all successful connections |
| `log_disconnections` | `on` | Log all disconnections |
| `log_duration` | `on` | Log statement durations |

For compliance workloads (PCI-DSS, SOC 2) also enable `log_checkpoints`, `pgaudit.log`, and `connection_throttling`.

### DataClassification Tag

This pattern uses `DataClassification = "Confidential"` (not `Internal`) because the database likely contains application data. Adjust to `Restricted` for PII/PHI workloads requiring stricter access controls.

## Connection Pooling

For high-concurrency applications, add **PgBouncer** (built into Flexible Server) or deploy **Azure Database for PostgreSQL Flexible Server** with built-in connection pooling port (6432):

```
app → psql-host:6432 (PgBouncer) → PostgreSQL (5432)
```

PgBouncer is configured per-database via the Azure portal or REST API (not currently exposed in azurerm 3.x Terraform).

## Backup and Recovery

- **PITR (Point-in-Time Restore)**: Automatic with configurable 7–35 day retention.
- **Geo-redundant backup**: Replicates backups to paired region. Required for BCDR compliance in regulated workloads.
- **Long-term retention**: Not natively available — implement custom pg_dump to Azure Blob Storage via Azure Automation or ADF.

## Security Hardening Checklist

- [ ] Enable Azure Defender for PostgreSQL (threat detection, anomaly alerts)
- [ ] Switch to Azure AD-only authentication (disable password auth) for zero-trust
- [ ] Enable `pgaudit` extension for detailed query-level audit logging
- [ ] Restrict subnet NSG to only allow inbound 5432 from application subnet CIDR
- [ ] Set up Key Vault secret expiry notification and rotation workflow
- [ ] Enable Transparent Data Encryption with CMK (requires Premium KV + user-assigned identity)
- [ ] Review and restrict `pg_hba.conf` entries via server configuration

## References

- [Flexible Server networking](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/concepts-networking)
- [High availability](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/concepts-high-availability)
- [Azure AD authentication](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/concepts-azure-ad-authentication)
- [Migrate from Single Server](https://learn.microsoft.com/en-us/azure/postgresql/migrate/concepts-single-to-flexible)
- [pgaudit extension](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/concepts-extensions)
