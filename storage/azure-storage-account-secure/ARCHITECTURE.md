# Architecture — Azure Storage Account Secure

## Overview

Security-hardened storage following CAF and Microsoft security benchmarks.

## Security Controls

- GRS replication for durability
- TLS 1.2 minimum
- Network rules: deny by default, Azure services bypass
- Shared access key disabled (RBAC only)
- Blob versioning and change feed enabled
- Soft-delete: 30 days
