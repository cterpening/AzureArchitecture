# Real-time Analytics Examples

This directory contains example code and data for testing the Real-time Analytics solution.

## Files

- `send_events.py` - Python script to generate and send events to Event Hubs
- `create-table.sql` - SQL script to create the output table in Azure SQL Database
- `sample-data.json` - Sample event data for testing
- `requirements.txt` - Python dependencies

## Prerequisites

- Python 3.7 or higher
- Azure Event Hub connection string
- Azure SQL Database (if using SQL output)

## Setup

### 1. Install Python Dependencies

```bash
pip install -r requirements.txt
```

### 2. Create SQL Table

Connect to your Azure SQL Database and run:

```bash
sqlcmd -S <server>.database.windows.net -d <database> -U <username> -P <password> -i create-table.sql
```

Or use Azure Data Studio / SQL Server Management Studio to execute `create-table.sql`.

## Usage

### Send Test Events

#### Basic Usage

Send 1000 events in batches of 100:

```bash
python send_events.py --connection-string "<your-connection-string>"
```

#### Custom Configuration

```bash
python send_events.py \
  --connection-string "<your-connection-string>" \
  --num-events 5000 \
  --batch-size 200 \
  --delay 0.5 \
  --verbose
```

#### Continuous Mode

Send events continuously at 10 events/second:

```bash
python send_events.py \
  --connection-string "<your-connection-string>" \
  --continuous \
  --rate 10
```

High-volume testing (100 events/second):

```bash
python send_events.py \
  --connection-string "<your-connection-string>" \
  --continuous \
  --rate 100
```

### Get Connection String

#### Using Azure CLI

```bash
# Get Event Hub namespace and name from Terraform/Bicep outputs
RESOURCE_GROUP="<your-resource-group>"
EVENTHUB_NAMESPACE="<your-eventhub-namespace>"
EVENTHUB_NAME="<your-eventhub-name>"

# Get connection string
az eventhubs eventhub authorization-rule keys list \
  --resource-group $RESOURCE_GROUP \
  --namespace-name $EVENTHUB_NAMESPACE \
  --eventhub-name $EVENTHUB_NAME \
  --name producer-send \
  --query primaryConnectionString -o tsv
```

#### Using Azure Portal

1. Navigate to your Event Hub namespace
2. Select your Event Hub
3. Go to "Shared access policies"
4. Select "producer-send"
5. Copy the "Connection string–primary key"

## Event Schema

Events are generated with the following schema:

```json
{
  "EventId": "evt-1714339200000-1234",
  "EventType": "Temperature",
  "DeviceId": "device-001",
  "Value": 72.5,
  "Unit": "Fahrenheit",
  "Timestamp": "2026-04-28T12:00:00Z",
  "Location": {
    "Latitude": 47.6062,
    "Longitude": -122.3321,
    "City": "Seattle"
  },
  "Metadata": {
    "Source": "IoT Sensor",
    "Version": "1.0",
    "Quality": "Good"
  }
}
```

### Event Types

The script generates events for the following types:

| Event Type | Value Range | Unit |
|------------|-------------|------|
| Temperature | 60.0 - 85.0 | Fahrenheit |
| Humidity | 30.0 - 70.0 | Percent |
| Pressure | 980.0 - 1020.0 | hPa |
| Vibration | 0.0 - 10.0 | mm/s |
| Power | 100.0 - 500.0 | Watts |

### Devices

Events are generated for 10 simulated devices:
- device-001 through device-010

### Locations

Events are randomly assigned to one of 5 cities:
- Seattle, WA
- New York, NY
- Los Angeles, CA
- Chicago, IL
- Houston, TX

## Monitoring

### View Events in Event Hub

```bash
# Monitor Event Hub metrics
az monitor metrics list \
  --resource $(az eventhubs namespace show --resource-group $RESOURCE_GROUP --name $EVENTHUB_NAMESPACE --query id -o tsv) \
  --metric "IncomingMessages,OutgoingMessages" \
  --start-time $(date -u -d '10 minutes ago' +%Y-%m-%dT%H:%M:%SZ) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%SZ)
```

### View Stream Analytics Processing

```bash
# Monitor Stream Analytics job
STREAM_ANALYTICS_JOB="<your-stream-analytics-job>"

az monitor metrics list \
  --resource $(az stream-analytics job show --resource-group $RESOURCE_GROUP --name $STREAM_ANALYTICS_JOB --query id -o tsv) \
  --metric "InputEvents,OutputEvents,WatermarkDelay" \
  --start-time $(date -u -d '10 minutes ago' +%Y-%m-%dT%H:%M:%SZ) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%SZ)
```

### Query SQL Database

```sql
-- View recent aggregations
SELECT TOP 100 *
FROM dbo.AggregatedEvents
ORDER BY WindowEnd DESC;

-- View event counts by type
SELECT 
    EventType,
    SUM(EventCount) AS TotalEvents,
    AVG(AvgValue) AS AvgValue
FROM dbo.AggregatedEvents
WHERE WindowEnd >= DATEADD(hour, -1, GETUTCDATE())
GROUP BY EventType
ORDER BY TotalEvents DESC;
```

## Troubleshooting

### Connection Issues

**Error**: "Connection refused" or "Authentication failed"

**Solution**:
- Verify connection string is correct
- Check Event Hub namespace firewall rules
- Ensure your IP is allowed (or Azure services are allowed)

### No Data in Outputs

**Error**: Events sent but no data in SQL/Storage

**Solution**:
1. Verify Stream Analytics job is running
2. Check job metrics for input/output events
3. Review diagnostic logs for errors
4. Verify SQL table exists and schema matches
5. Check output connection strings

### High Watermark Delay

**Error**: Watermark delay increasing

**Solution**:
- Increase streaming units
- Optimize query (avoid cross-partition operations)
- Check output sink performance
- Reduce event rate temporarily

## Performance Testing

### Load Testing Scenarios

#### Scenario 1: Steady State (10 events/sec)
```bash
python send_events.py \
  --connection-string "<connection-string>" \
  --continuous \
  --rate 10
```

#### Scenario 2: Medium Load (100 events/sec)
```bash
python send_events.py \
  --connection-string "<connection-string>" \
  --continuous \
  --rate 100
```

#### Scenario 3: High Load (1000 events/sec)
```bash
# Run multiple instances in parallel
for i in {1..10}; do
  python send_events.py \
    --connection-string "<connection-string>" \
    --continuous \
    --rate 100 &
done
```

#### Scenario 4: Burst Load
```bash
# Send large batch quickly
python send_events.py \
  --connection-string "<connection-string>" \
  --num-events 10000 \
  --batch-size 1000 \
  --delay 0
```

### Monitoring During Load Tests

Monitor these metrics:
- Event Hub: Incoming/Outgoing messages, Throttled requests
- Stream Analytics: Input/Output events, Watermark delay, SU utilization
- SQL Database: DTU/CPU usage, Query performance
- Storage: Transaction rate, Latency

## Additional Resources

- [Azure Event Hubs Python SDK](https://github.com/Azure/azure-sdk-for-python/tree/main/sdk/eventhub/azure-eventhub)
- [Stream Analytics Query Language](https://learn.microsoft.com/en-us/stream-analytics-query/stream-analytics-query-language-reference)
- [Azure SQL Database Documentation](https://learn.microsoft.com/en-us/azure/azure-sql/)

## Support

For issues with these examples, refer to the main README.md in the parent directory.