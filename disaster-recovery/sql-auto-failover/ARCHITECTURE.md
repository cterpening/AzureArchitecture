# Architecture Notes — DR for Azure SQL with Auto-Failover Groups

## Design Decisions

### Auto-Failover Groups vs Active Geo-Replication
Auto-Failover Groups are the preferred DR mechanism for Azure SQL:
| Feature | Auto-Failover Group | Active Geo-Replication |
|---------|-------------------|----------------------|
| Listener endpoint | ✅ Single DNS name | ❌ Must manage server FQDNs |
| Automatic failover | ✅ Configurable grace period | ❌ Manual only |
| Multi-database support | ✅ Multiple DBs in one group | Per-database |
| Read-only endpoint | ✅ Included | ✅ Included |

### Grace Period (60 minutes)
The `grace_minutes = 60` setting means:
- Azure waits 60 minutes of continuous primary unavailability before automatic failover
- Prevents unnecessary failovers from transient network issues
- Production workloads should tune this based on RTO requirements (lower = faster failover, higher = fewer false positives)

### GeneralPurpose GP_Gen5_2
- 2 vCores sufficient for sandbox/dev
- Production: choose Business Critical for in-memory OLTP and faster failover (committed reads from secondary)
- Business Critical also supports Availability Zones within a region

### Application Connection String
Applications must connect using the failover group listener, not the server FQDN:
```
Server=fog-sql-dr-dev.database.windows.net;Database=db-sql-dr;...
```
This listener automatically points to the current primary after failover.

## RTO / RPO Targets

| Metric | Target | Mechanism |
|--------|--------|-----------|
| RTO | < 5 min (auto) | Automatic failover after grace period |
| RPO | < 5 seconds | Async replication lag at time of failure |
| Manual failover | < 30 seconds | `az sql failover-group set-primary` |

## Security Considerations

- SQL Server SystemAssigned MSI: used for Azure AD authentication and transparent data encryption
- Enable Azure AD-only authentication in production (`azurerm_mssql_server_microsoft_support_auditing_policy`)
- SQL admin password marked `sensitive = true` in Terraform — inject via Key Vault in CI/CD
- Enable Advanced Threat Protection on both servers in production

## Known Gaps (sandbox vs production)

1. No firewall rules — production should add `azurerm_mssql_firewall_rule` for allowed IPs or use Private Endpoint
2. No Azure AD admin — production should set `azuread_administrator` block for Entra ID authentication
3. No Transparent Data Encryption with CMK — sandbox uses service-managed key
4. No long-term backup retention — configure `azurerm_mssql_database_extended_auditing_policy`
5. No elastic pool — production with multiple DBs should consider Elastic Pool for cost optimisation

## References

- [Auto-failover groups overview](https://learn.microsoft.com/en-us/azure/azure-sql/database/auto-failover-group-overview)
- [Business continuity overview](https://learn.microsoft.com/en-us/azure/azure-sql/database/business-continuity-high-availability-disaster-recover-hadr-overview)
- [DR architecture guidance](https://learn.microsoft.com/en-us/azure/architecture/solutions/sql-failover-group)
