# Real-time Analytics with Azure Stream Analytics

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

This implementation provides a production-ready real-time analytics solution using Azure Stream Analytics for processing streaming data from Azure Event Hubs.

For Kubernetes-based processing of a Cosmos sensor stream through Kafka into PostgreSQL, follow the [AKS sensor pipeline and restart drill](sensor-stream/README.md).

## Source

This implementation is based on the Azure Architecture Center reference architecture:

- **Article**: [Stream processing with Azure Stream Analytics](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/data/stream-processing-stream-analytics)
- **Browse**: [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)

## Overview

This solution demonstrates how to build a real-time analytics pipeline that ingests streaming data, processes it with windowing and aggregations, and outputs results to multiple destinations for visualization and storage.

### Key Features

- **Event Ingestion**: Azure Event Hubs for high-throughput data ingestion
- **Stream Processing**: Azure Stream Analytics for real-time data transformation
- **Multiple Outputs**: SQL Database, Power BI, and Storage for different use cases
- **Monitoring**: Application Insights and diagnostic settings for observability
- **Security**: Managed identities and RBAC for secure access
- **Scalability**: Auto-scaling capabilities for handling variable workloads

## Architecture

The solution implements the following components:

1. **Event Hubs Namespace**: Ingests streaming data from multiple sources
2. **Stream Analytics Job**: Processes data with SQL-like queries
3. **SQL Database**: Stores aggregated results for reporting
4. **Storage Account**: Archives raw and processed data
5. **Power BI**: Real-time dashboards (optional)
6. **Application Insights**: Monitoring and diagnostics
7. **Key Vault**: Secure storage for connection strings and secrets

### Data Flow

1. Data producers send events to Event Hubs
2. Stream Analytics job reads from Event Hubs
3. Query processes data with windowing, filtering, and aggregations
4. Results are written to multiple outputs:
   - SQL Database for structured reporting
   - Storage Account for archival
   - Power BI for real-time dashboards

## Prerequisites

- Azure subscription with appropriate permissions
- Terraform >= 1.0 or Azure CLI with Bicep
- Azure CLI for authentication
- (Optional) Power BI account for dashboard output

## Quick Start

### Using Terraform

1. **Initialize Terraform**:
   ```bash
   cd data/real-time-analytics-stream-analytics
   terraform -chdir=terraform init
   ```

2. **Configure Variables**:
   ```bash
   cp terraform/terraform.tfvars.example terraform/terraform.tfvars
   # Edit terraform/terraform.tfvars with your values
   ```

3. **Review Plan**:
   ```bash
   terraform -chdir=terraform plan
   ```

4. **Deploy**:
   ```bash
   terraform -chdir=terraform apply
   ```

### Using Bicep

1. **Create Parameters File**:
   ```bash
   cd data/real-time-analytics-stream-analytics/bicep
   cp parameters.example.json parameters.json
   # Edit parameters.json with your values
   ```

2. **Deploy**:
   ```bash
   az deployment sub create \
     --location eastus \
     --template-file main.bicep \
     --parameters parameters.json
   ```

## Configuration

### Key Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `location` | Azure region | `eastus` |
| `environment` | Environment name | `dev` |
| `event_hub_partition_count` | Number of Event Hub partitions | `4` |
| `event_hub_retention_days` | Event retention period | `7` |
| `streaming_units` | Stream Analytics streaming units | `3` |
| `enable_power_bi_output` | Enable Power BI output | `false` |
| `enable_sql_output` | Enable SQL Database output | `true` |
| `enable_storage_output` | Enable Storage output | `true` |

### Stream Analytics Query

The default query performs the following operations:

- **Tumbling Window**: 5-minute aggregation windows
- **Filtering**: Removes invalid or test data
- **Aggregations**: COUNT, AVG, MIN, MAX by category
- **Multiple Outputs**: Routes to SQL, Storage, and Power BI

Example query structure:
```sql
-- Filter and transform input
WITH FilteredEvents AS (
    SELECT
        EventId,
        EventType,
        Value,
        System.Timestamp() AS EventTime
    FROM
        [input-eventhub]
    WHERE
        EventType IS NOT NULL
)

-- Aggregate with tumbling window
SELECT
    EventType,
    COUNT(*) AS EventCount,
    AVG(Value) AS AvgValue,
    MIN(Value) AS MinValue,
    MAX(Value) AS MaxValue,
    System.Timestamp() AS WindowEnd
INTO
    [output-sql]
FROM
    FilteredEvents
GROUP BY
    EventType,
    TumblingWindow(minute, 5)
```

## Outputs

After deployment, the following outputs are available:

- `event_hub_namespace_name`: Event Hubs namespace name
- `event_hub_name`: Event Hub name
- `stream_analytics_job_name`: Stream Analytics job name
- `sql_server_fqdn`: SQL Server fully qualified domain name
- `sql_database_name`: SQL Database name
- `storage_account_name`: Storage account name
- `application_insights_instrumentation_key`: Application Insights key

## Testing

### Send Test Events

Use the provided example data generator:

```bash
cd examples
python send_events.py --connection-string "<event-hub-connection-string>"
```

### Monitor Stream Analytics Job

1. Navigate to Azure Portal
2. Open the Stream Analytics job
3. View the monitoring dashboard
4. Check input/output metrics
5. Review diagnostic logs

### Query Results

**SQL Database**:
```sql
SELECT TOP 100 *
FROM dbo.AggregatedEvents
ORDER BY WindowEnd DESC
```

**Storage Account**:
- Navigate to the container in Azure Portal
- Download and review archived data files

## Monitoring and Alerts

The solution includes:

- **Diagnostic Settings**: Logs and metrics sent to Log Analytics
- **Application Insights**: Job performance and errors
- **Metric Alerts**:
  - High input event rate
  - Processing errors
  - Output failures
  - Resource utilization

### Key Metrics

- **Input Events**: Events received from Event Hubs
- **Output Events**: Events written to outputs
- **Runtime Errors**: Processing failures
- **Data Conversion Errors**: Schema mismatches
- **Watermark Delay**: Processing lag

## Scaling

### Streaming Units

Adjust streaming units based on workload:

- **1-3 SUs**: Development and testing
- **3-6 SUs**: Light production workloads
- **6+ SUs**: High-throughput production

### Event Hub Partitions

Scale Event Hubs for higher throughput:

- **2-4 partitions**: Development
- **4-8 partitions**: Production
- **8-32 partitions**: High-volume scenarios

## Security

### Managed Identities

The Stream Analytics job uses system-assigned managed identity to access:

- Event Hubs (Azure Event Hubs Data Receiver)
- SQL Database (db_datawriter role)
- Storage Account (Storage Blob Data Contributor)

### Network Security

Optional features:

- Private endpoints for Event Hubs and Storage
- VNet integration for Stream Analytics
- Firewall rules for SQL Database

### Secrets Management

Connection strings and credentials stored in Key Vault:

- Event Hubs connection string
- SQL Database connection string
- Storage account keys
- Power BI credentials (if enabled)

## Cost Optimization

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $10.33 | $314.13 | $3,769.61 |
| Including example usage | $10.79 | $328.15 | $3,937.78 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


### Recommendations

1. **Right-size Streaming Units**: Start with 3 SUs and scale based on metrics
2. **Event Hub Retention**: Use 1-7 days based on requirements
3. **SQL Database Tier**: Use Basic/Standard for development
4. **Storage Lifecycle**: Archive old data to cool/archive tiers
5. **Stop Jobs**: Pause Stream Analytics jobs when not in use

### Estimated Monthly Costs

- Stream Analytics (3 SUs): ~$270
- Event Hubs (Standard): ~$22
- SQL Database (S1): ~$30
- Storage (Standard): ~$5
- **Total**: ~$327/month

## Troubleshooting

### Common Issues

**Job Not Starting**:
- Check managed identity permissions
- Verify input/output configurations
- Review diagnostic logs

**No Output Data**:
- Verify query syntax
- Check input event format
- Review data conversion errors

**High Watermark Delay**:
- Increase streaming units
- Optimize query performance
- Check output sink performance

### Diagnostic Queries

```kusto
// Stream Analytics errors
AzureDiagnostics
| where ResourceProvider == "MICROSOFT.STREAMANALYTICS"
| where Level == "Error"
| order by TimeGenerated desc

// Input event rate
AzureMetrics
| where ResourceProvider == "MICROSOFT.STREAMANALYTICS"
| where MetricName == "InputEvents"
| summarize sum(Total) by bin(TimeGenerated, 5m)
```

## Examples

The `examples/` directory contains:

- **send_events.py**: Python script to generate and send test events
- **sample_data.json**: Sample event data
- **queries/**: Example Stream Analytics queries
- **dashboard.pbix**: Power BI dashboard template (optional)

## Clean Up

### Terraform

```bash
terraform -chdir=terraform destroy
```

### Bicep

```bash
az group delete --name <resource-group-name> --yes
```

## Additional Resources

- [Azure Stream Analytics Documentation](https://learn.microsoft.com/en-us/azure/stream-analytics/)
- [Stream Analytics Query Language](https://learn.microsoft.com/en-us/stream-analytics-query/stream-analytics-query-language-reference)
- [Event Hubs Documentation](https://learn.microsoft.com/en-us/azure/event-hubs/)
- [Real-time Analytics Best Practices](https://learn.microsoft.com/en-us/azure/architecture/best-practices/real-time-analytics)

## Support

For issues and questions:

1. Check the [troubleshooting section](#troubleshooting)
2. Review Azure Stream Analytics documentation
3. Open an issue in the repository

## License

This implementation is provided as-is under the MIT License.

Set `TF_VAR_sql_admin_password` to reuse a SQL credential or omit it to generate one. The Stream Analytics SQL output and Key Vault connection string use the same password as the SQL server.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-eventhub-namespace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventhub-namespace/azurerm/0.2.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/real-time-analytics-stream-analytics/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-hub/namespace 0.15.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-hub/namespace/0.15.3/avm/res/event-hub/namespace). For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics`, `Basic`, `InstanceAndAppAdvanced`, `Transaction`, and `WorkloadManagement` through `enabled_metric`. Key Vault explicitly uses access policies. Check the parent storage account ARM ID for each container in the plan. Check each Event Hub’s namespace ARM ID, partition count, and retention in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
