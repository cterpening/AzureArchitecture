# Azure Stream Analytics

Pattern #189 — Real-time data stream processing with Azure Stream Analytics.

## Overview

Azure Stream Analytics is a fully managed, serverless real-time analytics service for processing IoT, event, and time-series data. This pattern deploys an ASA job with 3 streaming units.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| ASA Job | `Microsoft.StreamAnalytics/streamingjobs` | Stream processing |

## References

- [Azure Stream Analytics overview](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-introduction)
