# Architecture — Azure Stream Analytics

## Pattern
Real-time event stream processing with SQL-like query language.

## Key Design Decisions

1. **Compatibility 1.2** — latest ASA query language features
2. **3 Streaming Units** — balanced throughput vs cost
3. **Adjust policy** — tolerate out-of-order events up to 50s
4. **Inputs**: Event Hubs, IoT Hub, Blob Storage
5. **Outputs**: SQL, CosmosDB, Power BI, ADX, Functions
