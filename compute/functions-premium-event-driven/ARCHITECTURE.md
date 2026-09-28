# Architecture Notes: Azure Functions Premium

## MSI-Based Service Bus Trigger

The trigger uses `ServiceBusConnection__fullyQualifiedNamespace` (double underscore = connection object property) with the function MSI granted `Azure Service Bus Data Receiver`. This avoids storing connection strings in app settings entirely.

Function code example:
```javascript
const { app } = require('@azure/functions');

app.serviceBusTrigger('processWork', {
    connection: 'ServiceBusConnection',
    queueName: 'work-queue',
    handler: async (message, context) => {
        context.log('Processing:', message);
    }
});
```

## VNet Integration Pattern

The Functions subnet uses `Microsoft.Web/serverFarms` delegation. All outbound traffic from the function app routes through the VNet — enabling access to:
- Private endpoints (SQL, Storage, Key Vault, Service Bus Premium)
- On-premises via VPN/ExpressRoute
- Internal services in the VNet

For inbound private access (no public hostname), add a Private Endpoint on the function app itself.

## Scaling Behaviour

| Trigger | Scale driver | Max instances |
|---|---|---|
| Service Bus | Active message count | 100 (EP1) |
| HTTP | Request concurrency | 100 (EP1) |
| Timer | Fixed | 1 |
| Blob | Blob count | 100 (EP1) |

Always-on keeps ≥1 instance warm (no cold start). `minimum_elastic_instance_count` in app settings controls the warm pool size.

## Durable Functions (Orchestration)

For long-running workflows, add Durable Functions:
```javascript
const df = require('durable-functions');

const orchestrator = df.orchestrator(function* (context) {
    const results = yield context.df.Task.all([
        context.df.callActivity('Step1', input),
        context.df.callActivity('Step2', input),
    ]);
    return results;
});
```

Durable state is stored in the linked Storage Account (Azure Table Storage + Azure Blob).

## References

- [Functions Premium plan](https://learn.microsoft.com/en-us/azure/azure-functions/functions-premium-plan)
- [MSI Service Bus trigger](https://learn.microsoft.com/en-us/azure/azure-functions/functions-identity-access-azure-sql-with-managed-identity)
- [Durable Functions](https://learn.microsoft.com/en-us/azure/azure-functions/durable/durable-functions-overview)
