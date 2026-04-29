# Real-time Analytics with Azure Stream Analytics - Architecture

## Overview

This document provides detailed architectural guidance for implementing real-time analytics using Azure Stream Analytics. The solution processes streaming data from Azure Event Hubs, applies transformations and aggregations, and outputs results to multiple destinations for storage, reporting, and visualization.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────┐
│                          Data Producers                                  │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐               │
│  │   IoT    │  │   Apps   │  │  Devices │  │  Systems │               │
│  │ Devices  │  │          │  │          │  │          │               │
│  └────┬─────┘  └────┬─────┘  └────┬─────┘  └────┬─────┘               │
└───────┼─────────────┼─────────────┼─────────────┼────────────────────┘
        │             │             │             │
        └─────────────┴─────────────┴─────────────┘
                          │
                          ▼
        ┌─────────────────────────────────────┐
        │     Azure Event Hubs Namespace      │
        │  ┌───────────────────────────────┐  │
        │  │      Event Hub (Input)        │  │
        │  │  - Partitions: 4-32           │  │
        │  │  - Retention: 1-7 days        │  │
        │  │  - Throughput: Auto-scale     │  │
        │  └───────────────┬───────────────┘  │
        └──────────────────┼───────────────────┘
                          │
                          ▼
        ┌─────────────────────────────────────┐
        │   Azure Stream Analytics Job        │
        │  ┌───────────────────────────────┐  │
        │  │   Query Processing Engine     │  │
        │  │  - Windowing Functions        │  │
        │  │  - Aggregations               │  │
        │  │  - Filtering & Joins          │  │
        │  │  - Streaming Units: 1-192     │  │
        │  └───────────────┬───────────────┘  │
        │                  │                   │
        │  ┌───────────────┴───────────────┐  │
        │  │    Managed Identity (RBAC)    │  │
        │  └───────────────────────────────┘  │
        └──────────────────┼───────────────────┘
                          │
        ┌─────────────────┴─────────────────┐
        │                                    │
        ▼                                    ▼
┌───────────────────┐            ┌───────────────────┐
│  Azure SQL        │            │  Storage Account  │
│  Database         │            │  (Data Lake)      │
│  - Aggregated     │            │  - Raw Events     │
│  - Structured     │            │  - Processed      │
│  - Queryable      │            │  - Archived       │
└─────────┬─────────┘            └─────────┬─────────┘
          │                                 │
          ▼                                 ▼
┌───────────────────┐            ┌───────────────────┐
│   Power BI        │            │  Azure Monitor    │
│   - Dashboards    │            │  - Metrics        │
│   - Real-time     │            │  - Logs           │
│   - Streaming     │            │  - Alerts         │
└───────────────────┘            └───────────────────┘
```

## Components

### 1. Azure Event Hubs

**Purpose**: High-throughput data ingestion service for streaming events.

**Configuration**:
- **Namespace**: Container for Event Hubs with shared settings
- **Event Hub**: Individual stream with partitions
- **Partitions**: 4-32 for parallel processing
- **Retention**: 1-7 days for replay capability
- **Throughput Units**: Auto-scale based on load

**Key Features**:
- Millions of events per second
- Ordered delivery per partition
- Consumer groups for multiple readers
- Capture to Storage for archival

**Best Practices**:
- Use partition keys for ordered processing
- Size partitions based on consumer parallelism
- Enable capture for compliance requirements
- Monitor throttling and adjust throughput

### 2. Azure Stream Analytics

**Purpose**: Real-time stream processing with SQL-like query language.

**Configuration**:
- **Streaming Units (SUs)**: 1-192 for compute capacity
- **Compatibility Level**: 1.2 (latest features)
- **Event Ordering**: Out-of-order tolerance
- **Late Arrival**: Configurable window

**Query Capabilities**:

#### Windowing Functions
```sql
-- Tumbling Window (non-overlapping)
SELECT
    DeviceId,
    AVG(Temperature) AS AvgTemp
FROM Input
GROUP BY DeviceId, TumblingWindow(minute, 5)

-- Hopping Window (overlapping)
SELECT
    DeviceId,
    COUNT(*) AS EventCount
FROM Input
GROUP BY DeviceId, HoppingWindow(minute, 10, 5)

-- Sliding Window (continuous)
SELECT
    DeviceId,
    MAX(Temperature) AS MaxTemp
FROM Input
GROUP BY DeviceId, SlidingWindow(minute, 5)

-- Session Window (activity-based)
SELECT
    UserId,
    COUNT(*) AS Actions
FROM Input
GROUP BY UserId, SessionWindow(minute, 5, 30)
```

#### Aggregations
```sql
-- Statistical aggregations
SELECT
    Category,
    COUNT(*) AS Count,
    AVG(Value) AS Average,
    MIN(Value) AS Minimum,
    MAX(Value) AS Maximum,
    STDEV(Value) AS StdDev,
    System.Timestamp() AS WindowEnd
FROM Input
GROUP BY Category, TumblingWindow(minute, 5)
```

#### Filtering and Transformation
```sql
-- Complex filtering
SELECT
    EventId,
    EventType,
    Value,
    CASE
        WHEN Value > 100 THEN 'High'
        WHEN Value > 50 THEN 'Medium'
        ELSE 'Low'
    END AS Priority
FROM Input
WHERE EventType IN ('Critical', 'Warning')
    AND Value IS NOT NULL
```

#### Joins
```sql
-- Stream-to-stream join
SELECT
    A.DeviceId,
    A.Temperature,
    B.Humidity
FROM InputStream1 A TIMESTAMP BY EventTime
JOIN InputStream2 B TIMESTAMP BY EventTime
    ON A.DeviceId = B.DeviceId
    AND DATEDIFF(second, A, B) BETWEEN 0 AND 10

-- Reference data join
SELECT
    I.DeviceId,
    I.Value,
    R.Location,
    R.Owner
FROM InputStream I
JOIN ReferenceData R
    ON I.DeviceId = R.DeviceId
```

**Performance Optimization**:
- Partition input and output for parallelism
- Use appropriate window sizes
- Minimize complex joins
- Monitor SU utilization (target 80%)

### 3. Azure SQL Database

**Purpose**: Structured storage for aggregated results and reporting.

**Configuration**:
- **Service Tier**: Basic/Standard/Premium based on workload
- **DTUs/vCores**: Right-sized for query performance
- **Geo-replication**: Optional for high availability
- **Elastic Pool**: For multiple databases

**Schema Design**:
```sql
-- Aggregated events table
CREATE TABLE dbo.AggregatedEvents (
    Id BIGINT IDENTITY(1,1) PRIMARY KEY,
    EventType NVARCHAR(50) NOT NULL,
    EventCount INT NOT NULL,
    AvgValue DECIMAL(18,2),
    MinValue DECIMAL(18,2),
    MaxValue DECIMAL(18,2),
    WindowStart DATETIME2 NOT NULL,
    WindowEnd DATETIME2 NOT NULL,
    ProcessedAt DATETIME2 DEFAULT GETUTCDATE(),
    INDEX IX_WindowEnd (WindowEnd DESC),
    INDEX IX_EventType (EventType)
)

-- Real-time metrics table
CREATE TABLE dbo.RealTimeMetrics (
    MetricId BIGINT IDENTITY(1,1) PRIMARY KEY,
    MetricName NVARCHAR(100) NOT NULL,
    MetricValue DECIMAL(18,4),
    Timestamp DATETIME2 NOT NULL,
    Tags NVARCHAR(MAX), -- JSON
    INDEX IX_Timestamp (Timestamp DESC),
    INDEX IX_MetricName (MetricName)
)
```

**Best Practices**:
- Use clustered indexes on timestamp columns
- Partition large tables by date
- Implement data retention policies
- Use columnstore for analytical queries

### 4. Azure Storage Account

**Purpose**: Data lake for raw events, processed data, and archival.

**Configuration**:
- **Account Type**: StorageV2 (general purpose v2)
- **Performance**: Standard (hot/cool/archive tiers)
- **Replication**: LRS/GRS based on requirements
- **Hierarchical Namespace**: Enabled for Data Lake Gen2

**Container Structure**:
```
datalake/
├── raw/
│   ├── 2026/
│   │   ├── 04/
│   │   │   ├── 28/
│   │   │   │   ├── events-00.json
│   │   │   │   ├── events-01.json
│   │   │   │   └── ...
├── processed/
│   ├── aggregated/
│   │   ├── 2026-04-28/
│   │   │   ├── hourly-summary.parquet
│   │   │   └── daily-summary.parquet
│   └── enriched/
│       └── 2026-04-28/
│           └── enriched-events.parquet
└── archive/
    └── 2026/
        └── Q2/
            └── april-events.zip
```

**Lifecycle Management**:
```json
{
  "rules": [
    {
      "name": "MoveToArchive",
      "enabled": true,
      "type": "Lifecycle",
      "definition": {
        "filters": {
          "blobTypes": ["blockBlob"],
          "prefixMatch": ["raw/"]
        },
        "actions": {
          "baseBlob": {
            "tierToCool": {
              "daysAfterModificationGreaterThan": 30
            },
            "tierToArchive": {
              "daysAfterModificationGreaterThan": 90
            },
            "delete": {
              "daysAfterModificationGreaterThan": 365
            }
          }
        }
      }
    }
  ]
}
```

### 5. Power BI (Optional)

**Purpose**: Real-time dashboards and visualization.

**Configuration**:
- **Streaming Dataset**: Direct from Stream Analytics
- **Push Dataset**: For historical data
- **Refresh Schedule**: Automated updates

**Dashboard Components**:
- Real-time event rate
- Aggregated metrics by category
- Trend analysis over time
- Anomaly detection alerts
- Geographic distribution (if applicable)

### 6. Azure Monitor

**Purpose**: Observability, diagnostics, and alerting.

**Components**:

#### Application Insights
- Job performance metrics
- Query execution time
- Error tracking
- Custom telemetry

#### Log Analytics
```kusto
// Stream Analytics diagnostics
AzureDiagnostics
| where ResourceProvider == "MICROSOFT.STREAMANALYTICS"
| where Category in ("Execution", "Authoring")
| project TimeGenerated, Level, Message, OperationName

// Input event metrics
AzureMetrics
| where ResourceProvider == "MICROSOFT.STREAMANALYTICS"
| where MetricName == "InputEvents"
| summarize TotalEvents = sum(Total) by bin(TimeGenerated, 5m)
| render timechart

// Watermark delay
AzureMetrics
| where MetricName == "WatermarkDelay"
| summarize AvgDelay = avg(Average) by bin(TimeGenerated, 1m)
| render timechart
```

#### Alerts
- High watermark delay (> 5 minutes)
- Runtime errors (> 10 per hour)
- Output failures (> 5%)
- SU utilization (> 90%)

### 7. Azure Key Vault

**Purpose**: Secure storage for secrets and connection strings.

**Stored Secrets**:
- Event Hubs connection strings
- SQL Database connection strings
- Storage account keys
- Power BI credentials
- API keys for external services

**Access Control**:
- Managed identity for Stream Analytics
- RBAC for administrators
- Access policies for applications
- Audit logging enabled

## Data Flow

### 1. Ingestion Phase

```
Data Producers → Event Hubs → Partitions → Consumer Groups
```

**Process**:
1. Producers send events to Event Hubs
2. Events distributed across partitions
3. Stream Analytics reads from consumer group
4. Events buffered for processing

**Event Format**:
```json
{
  "eventId": "evt-12345",
  "eventType": "Temperature",
  "deviceId": "device-001",
  "value": 72.5,
  "unit": "fahrenheit",
  "timestamp": "2026-04-28T23:00:00Z",
  "location": {
    "latitude": 47.6062,
    "longitude": -122.3321
  },
  "metadata": {
    "source": "sensor",
    "version": "1.0"
  }
}
```

### 2. Processing Phase

```
Event Hubs → Stream Analytics Query → Transformations → Outputs
```

**Query Stages**:

1. **Input Parsing**:
   ```sql
   SELECT
       eventId,
       eventType,
       deviceId,
       value,
       CAST(timestamp AS datetime) AS EventTime
   FROM [input-eventhub] TIMESTAMP BY timestamp
   ```

2. **Filtering**:
   ```sql
   WHERE eventType IS NOT NULL
       AND value BETWEEN 0 AND 1000
       AND deviceId LIKE 'device-%'
   ```

3. **Enrichment**:
   ```sql
   SELECT
       I.*,
       R.Location,
       R.Owner,
       R.Threshold
   FROM Input I
   JOIN ReferenceData R ON I.deviceId = R.deviceId
   ```

4. **Aggregation**:
   ```sql
   SELECT
       eventType,
       COUNT(*) AS eventCount,
       AVG(value) AS avgValue,
       MIN(value) AS minValue,
       MAX(value) AS maxValue,
       System.Timestamp() AS windowEnd
   GROUP BY eventType, TumblingWindow(minute, 5)
   ```

5. **Output Routing**:
   ```sql
   -- To SQL Database
   INTO [output-sql]
   
   -- To Storage
   INTO [output-storage]
   
   -- To Power BI
   INTO [output-powerbi]
   ```

### 3. Output Phase

```
Stream Analytics → Multiple Outputs → Storage/Reporting/Visualization
```

**Output Configurations**:

**SQL Database**:
- Batch size: 100-10,000 rows
- Write mode: Append
- Table: Pre-created schema
- Error handling: Retry with backoff

**Storage Account**:
- Path pattern: `{date}/{time}/events.json`
- Format: JSON/CSV/Parquet
- Compression: GZip
- Partitioning: By date and hour

**Power BI**:
- Dataset: Streaming
- Max rows: 200,000
- Retention: 1 hour
- Refresh: Real-time

## Security Architecture

### Identity and Access Management

```
┌─────────────────────────────────────────────────────────┐
│              Azure Active Directory                      │
│  ┌───────────────────────────────────────────────────┐  │
│  │         Managed Identity (Stream Analytics)       │  │
│  └───────────────┬───────────────────────────────────┘  │
└──────────────────┼───────────────────────────────────────┘
                   │
        ┌──────────┴──────────┐
        │                     │
        ▼                     ▼
┌───────────────┐     ┌───────────────┐
│  Event Hubs   │     │  SQL Database │
│  RBAC Roles:  │     │  RBAC Roles:  │
│  - Data       │     │  - Contributor│
│    Receiver   │     │  - db_writer  │
└───────────────┘     └───────────────┘
        │                     │
        ▼                     ▼
┌───────────────┐     ┌───────────────┐
│   Storage     │     │  Key Vault    │
│  RBAC Roles:  │     │  RBAC Roles:  │
│  - Blob Data  │     │  - Secrets    │
│    Contributor│     │    User       │
└───────────────┘     └───────────────┘
```

### Network Security

**Private Endpoints** (Optional):
- Event Hubs private endpoint
- Storage private endpoint
- SQL Database private endpoint
- VNet integration for Stream Analytics

**Firewall Rules**:
- Event Hubs: IP restrictions
- SQL Database: Azure services + specific IPs
- Storage: Selected networks only

### Data Protection

**Encryption**:
- At rest: Azure Storage Service Encryption (SSE)
- In transit: TLS 1.2+
- Key management: Azure Key Vault

**Compliance**:
- Data residency: Region-specific deployment
- Audit logging: All access logged
- Data retention: Configurable policies

## Scalability and Performance

### Horizontal Scaling

**Event Hubs**:
- Increase partition count (requires recreation)
- Enable auto-inflate for throughput units
- Use multiple Event Hubs for different streams

**Stream Analytics**:
- Increase streaming units (1-192)
- Partition queries with PARTITION BY
- Use multiple jobs for different workloads

**SQL Database**:
- Scale up service tier
- Use elastic pools
- Implement read replicas

### Performance Tuning

**Query Optimization**:
```sql
-- Efficient: Partition-aligned query
SELECT
    DeviceId,
    AVG(Value) AS AvgValue
FROM Input PARTITION BY DeviceId
GROUP BY DeviceId, TumblingWindow(minute, 5)

-- Inefficient: Cross-partition aggregation
SELECT
    AVG(Value) AS GlobalAvg
FROM Input
GROUP BY TumblingWindow(minute, 5)
```

**Parallelization**:
- Input partitions = Output partitions = Query partitions
- Streaming units ≥ Max(Input partitions, Output partitions)
- Monitor partition skew

**Buffering**:
- Adjust out-of-order tolerance
- Configure late arrival window
- Balance latency vs. completeness

### Monitoring Metrics

**Key Performance Indicators**:
- **Input Event Rate**: Events/second from Event Hubs
- **Output Event Rate**: Events/second to outputs
- **Watermark Delay**: Processing lag in seconds
- **SU Utilization**: Percentage of compute used
- **Backlogged Input Events**: Unprocessed events
- **Runtime Errors**: Processing failures
- **Data Conversion Errors**: Schema mismatches

**Thresholds**:
- SU Utilization: < 80% (scale up if higher)
- Watermark Delay: < 60 seconds (optimize if higher)
- Error Rate: < 1% (investigate if higher)

## High Availability and Disaster Recovery

### Availability

**Event Hubs**:
- Zone-redundant namespace (3 zones)
- Geo-disaster recovery pairing
- Automatic failover

**Stream Analytics**:
- Job-level redundancy (deploy to multiple regions)
- Checkpoint-based recovery
- Automatic restart on failure

**SQL Database**:
- Zone-redundant configuration
- Active geo-replication
- Auto-failover groups

**Storage**:
- Geo-redundant storage (GRS)
- Read-access geo-redundant (RA-GRS)
- Zone-redundant storage (ZRS)

### Disaster Recovery

**RTO/RPO Targets**:
- RTO: < 15 minutes (job restart)
- RPO: < 5 minutes (checkpoint interval)

**Recovery Procedures**:
1. Monitor job health
2. Automatic restart on transient failures
3. Manual intervention for persistent issues
4. Failover to secondary region if needed
5. Restore from checkpoints

**Backup Strategy**:
- Event Hubs: Capture to Storage
- SQL Database: Automated backups (7-35 days)
- Storage: Soft delete + versioning
- Configuration: Infrastructure as Code

## Cost Optimization

### Resource Sizing

**Development**:
- Event Hubs: Basic tier, 2 partitions
- Stream Analytics: 1-3 SUs
- SQL Database: Basic tier
- Storage: Standard LRS

**Production**:
- Event Hubs: Standard tier, 4-8 partitions
- Stream Analytics: 3-6 SUs (auto-scale)
- SQL Database: Standard S1-S3
- Storage: Standard GRS

### Cost Reduction Strategies

1. **Right-size Streaming Units**:
   - Start with 3 SUs
   - Monitor utilization
   - Scale based on metrics

2. **Optimize Event Hub Retention**:
   - Use 1-day retention for real-time only
   - Enable capture for archival
   - Implement lifecycle policies

3. **SQL Database Optimization**:
   - Use elastic pools for multiple databases
   - Implement data retention
   - Consider serverless tier for dev/test

4. **Storage Lifecycle**:
   - Move to cool tier after 30 days
   - Archive after 90 days
   - Delete after retention period

5. **Job Scheduling**:
   - Stop jobs during off-hours (dev/test)
   - Use scheduled start/stop
   - Implement auto-pause for low activity

### Cost Monitoring

```kusto
// Cost analysis query
AzureDiagnostics
| where ResourceProvider in (
    "MICROSOFT.EVENTHUB",
    "MICROSOFT.STREAMANALYTICS",
    "MICROSOFT.SQL",
    "MICROSOFT.STORAGE"
)
| summarize ResourceCount = dcount(Resource) by ResourceProvider
| extend EstimatedMonthlyCost = case(
    ResourceProvider == "MICROSOFT.STREAMANALYTICS", ResourceCount * 270,
    ResourceProvider == "MICROSOFT.EVENTHUB", ResourceCount * 22,
    ResourceProvider == "MICROSOFT.SQL", ResourceCount * 30,
    ResourceProvider == "MICROSOFT.STORAGE", ResourceCount * 5,
    0
)
| project ResourceProvider, ResourceCount, EstimatedMonthlyCost
```

## Best Practices

### Development

1. **Query Development**:
   - Test queries with sample data
   - Use Visual Studio Code with Stream Analytics extension
   - Validate with local testing
   - Version control query definitions

2. **Error Handling**:
   - Implement try-catch in UDFs
   - Use COALESCE for null handling
   - Validate input schema
   - Log errors to diagnostics

3. **Testing**:
   - Unit test queries with sample data
   - Integration test with test Event Hub
   - Load test with production-like volume
   - Validate output schema

### Operations

1. **Monitoring**:
   - Set up alerts for critical metrics
   - Create dashboards for visibility
   - Review logs regularly
   - Track SLA compliance

2. **Maintenance**:
   - Update compatibility level
   - Optimize queries periodically
   - Review and adjust scaling
   - Clean up old data

3. **Documentation**:
   - Document query logic
   - Maintain runbooks
   - Track configuration changes
   - Update architecture diagrams

### Security

1. **Access Control**:
   - Use managed identities
   - Implement least privilege
   - Rotate secrets regularly
   - Audit access logs

2. **Data Protection**:
   - Enable encryption
   - Implement data masking
   - Use private endpoints
   - Comply with regulations

3. **Compliance**:
   - Document data flows
   - Implement retention policies
   - Enable audit logging
   - Regular security reviews

## Troubleshooting Guide

### Common Issues

**Issue**: Job not starting
- **Cause**: Invalid credentials or permissions
- **Solution**: Verify managed identity roles, check connection strings

**Issue**: No output data
- **Cause**: Query errors or output configuration
- **Solution**: Check diagnostics logs, validate query syntax, test outputs

**Issue**: High watermark delay
- **Cause**: Insufficient streaming units or slow outputs
- **Solution**: Increase SUs, optimize query, check output performance

**Issue**: Data conversion errors
- **Cause**: Schema mismatch between input and query
- **Solution**: Validate input format, use TRY_CAST, handle nulls

### Diagnostic Queries

```kusto
// Recent errors
AzureDiagnostics
| where ResourceProvider == "MICROSOFT.STREAMANALYTICS"
| where Level == "Error"
| project TimeGenerated, Message, OperationName
| order by TimeGenerated desc
| take 50

// SU utilization trend
AzureMetrics
| where MetricName == "ResourceUtilization"
| summarize AvgUtilization = avg(Average) by bin(TimeGenerated, 5m)
| render timechart

// Input vs output events
AzureMetrics
| where MetricName in ("InputEvents", "OutputEvents")
| summarize Events = sum(Total) by MetricName, bin(TimeGenerated, 5m)
| render timechart
```

## References

- [Azure Stream Analytics Documentation](https://learn.microsoft.com/en-us/azure/stream-analytics/)
- [Stream Analytics Query Language](https://learn.microsoft.com/en-us/stream-analytics-query/stream-analytics-query-language-reference)
- [Event Hubs Documentation](https://learn.microsoft.com/en-us/azure/event-hubs/)
- [Real-time Analytics Architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/data/stream-processing-stream-analytics)
- [Stream Analytics Best Practices](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-best-practices)