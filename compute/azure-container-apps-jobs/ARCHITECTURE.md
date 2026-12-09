# Architecture — Azure Container Apps Jobs

## Overview

Azure Container Apps Jobs run containerized workloads on-demand (manual), on a schedule (cron), or event-driven (KEDA).

## Key Features

- Manual trigger with configurable parallelism
- 600-second replica timeout
- Log Analytics integration for observability

## Optional Atlas-to-Fabric mirror

```mermaid
flowchart LR
    Source["MongoDB Atlas collection"] -->|Ordered initial pages and change stream| Job["Scheduled Container Apps job"]
    Vault["Key Vault"] -->|Atlas URI via managed identity| Job
    Job -->|Pending bytes, cursor and sequence| State["Dedicated MongoDB checkpoint collection"]
    Job -->|Sequential Parquet files| Landing["OneLake open-mirror landing zone"]
    Landing -->|Fabric ingestion| Table["Mirrored Delta table"]
```

The publisher keeps the pending file until it can confirm the blob contents. It resumes after interruption and rejects conflicts with another publisher. The data owner provides Atlas, the Fabric item, user-assigned identity, registry and secret. The deployment owner manages the optional job and its schedule. [Setup, permissions and recovery](examples/atlas-mirror/README.md)
