# Architecture — Azure Data Factory

## Pattern
Serverless ETL/ELT pipelines for data movement between 100+ connectors.

## Key Design Decisions

1. **System identity** — no stored credentials for source/sink access
2. **Integration Runtime** — auto-resolve for cloud, self-hosted for on-prem
3. **Pipelines** — parameterized for reuse across environments
4. **Monitoring** — built-in run history and alerts
