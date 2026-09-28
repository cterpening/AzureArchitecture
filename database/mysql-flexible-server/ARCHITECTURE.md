# Architecture — Azure Database for MySQL Flexible Server

## Design Decisions

- **MySQL Flexible Server Architecture**: Uses the modern Linux-based Flexible Server model providing better control over server parameters, scheduled maintenance, and zone-redundant HA compared to legacy Single Server.
- **Enforced Encryption in Transit**: `require_secure_transport` is set to `ON` across all server configurations to guarantee TLS encryption for client communication.
- **Configurable High Availability**: Supports seamless failover with SameZone standby provisioning based on the `enable_ha` variable.
- **Optimized Engine Parameters**: Sets `innodb_buffer_pool_size` explicitly to guarantee adequate memory caching for InnoDB tables.
- **Centralized Log Streaming**: Sends MySQL Audit and Slow Query logs directly to Azure Monitor Log Analytics for continuous query optimization and security auditing.

## MySQL Flexible Server Architecture

```
Application Workloads / Microservices
                 │
                 │ TLS 1.2+ Encrypted Connection (Port 3306)
                 ▼
┌────────────────────────────────────────────────────────┐
│     Azure Database for MySQL Flexible Server           │
│     (MySQL 8.0.21 - Zone 1)                            │
│                                                        │
│  ┌──────────────────────────────────────────────────┐  │
│  │ Server Configurations                            │  │
│  │  ├─ require_secure_transport = ON                │  │
│  │  └─ innodb_buffer_pool_size = 134217728          │  │
│  └──────────────────────────────────────────────────┘  │
│                                                        │
│  ┌──────────────────────────────────────────────────┐  │
│  │ Database Schema: [ {projectName}db ]             │  │
│  │  └─ Charset: utf8mb4 / Collation: unicode_ci    │  │
│  └──────────────────────────────────────────────────┘  │
│                                                        │
│  ┌──────────────────────────────────────────────────┐  │
│  │ Optional High Availability: SameZone Standby     │  │
│  └──────────────────────────────────────────────────┘  │
└──────────────────────────┬─────────────────────────────┘
                           │
                           │ Audit Logs & Slow Query Logs
                           ▼
              [ Log Analytics Workspace ]
```

## CAF Tags Applied

| Tag | Value |
|---|---|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
