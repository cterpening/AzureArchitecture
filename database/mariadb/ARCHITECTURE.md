# Architecture: Azure Database for MariaDB

## Design Decisions

### Public Network Disabled
`public_network_access_enabled = false` disabled public internet access. The starter did not provision a private client connection.

### Basic SKU
The original example selected B_Gen5_1 (1 vCore, Basic tier) for development and testing.

### Retirement Notice
Azure Database for MariaDB retired on September 19, 2025. Microsoft identifies Azure Database for MySQL Flexible Server as the migration target. Validate engine-specific schema, data and application behavior against the selected MySQL version. [Microsoft lifecycle and migration guidance](https://learn.microsoft.com/lifecycle/announcements/azure-products-retirement-september-2025)

## Migration Path (MariaDB → MySQL Flexible)

```
MariaDB logical backup
   │  restore and reconcile records
   ▼
MySQL Flexible Server
   │  test application reads and writes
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
