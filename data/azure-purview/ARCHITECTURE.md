# Architecture — Microsoft Purview

## Pattern
Enterprise data governance hub for discovery, classification, and lineage.

## Key Design Decisions

1. **System identity** — used for data source scanning (register sources)
2. **Data Map** — automatic lineage from ADF, Synapse, Databricks
3. **Sensitivity labels** — Microsoft 365 labels extended to Azure data
4. **Collections** — hierarchical access control for data assets
