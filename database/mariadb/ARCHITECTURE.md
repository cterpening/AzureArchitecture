# Architecture: Azure Database for MariaDB

## Design Decisions

### Public Network Disabled
`public_network_access_enabled = false` prevents public internet access. Connect via VNet service endpoint or Private Endpoint (add post-deploy).

### Basic SKU
B_Gen5_1 (1 vCore, Basic tier) is suitable for dev/test. For production, use General Purpose or Memory Optimized tiers.

### Retirement Notice
Azure Database for MariaDB retires September 19, 2025. New workloads should use Azure Database for MySQL Flexible Server which has full MariaDB compatibility.

## Migration Path (MariaDB → MySQL Flexible)

```
MariaDB Server (retiring Sept 2025)
   │  mysqldump / Azure DMS
   ▼
MySQL Flexible Server (General Purpose Burstable)
   │  Compatible with MariaDB 10.x workloads
   ▼
Update connection string: host suffix changes from
  .mariadb.database.azure.com → .mysql.database.azure.com
```

## Security Architecture

| Control | Implementation |
|---|---|
| Network | Public access disabled |
| Transport | SSL enforced, TLS 1.2+ |
| Credentials | Admin password (use Key Vault in production) |
| Backup | 7-day retention, LRS |
| CAF tagging | All 6 mandatory tags applied |
