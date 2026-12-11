# Enterprise order fulfilment

`POST /enterprise/orders` on the existing API Management gateway validates an order and returns HTTP 202 after Service Bus accepts it. A Consumption Logic App polls `orders`, uses PeekLock and calls the enterprise fulfilment API. It publishes `Enterprise.OrderCompleted` to Event Grid after a confirmed business receipt, then settles the queue message. Event Grid forwards completions to the starter's `notifications` queue using its managed identity. [Enterprise integration architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/integration/queues-events)

## Connect an existing backend

1. Supply an API Management instance in the starter resource group with a system-assigned identity, an HTTPS fulfilment API that trusts Microsoft Entra tokens, and globally available names in `config.example.json`. Supply this object as `enterprise_orders` in either Terraform root or `enterpriseOrders` in either Bicep root. Keep both existing queue names in any custom Terraform queue map. The integration uses public Azure service endpoints. An existing firewall or private network must permit the data paths from the selected gateway and workflow.
2. The deployment identity needs permission to write APIM child resources and create role assignments. The API requires an APIM subscription. Issue a subscription scoped to the API or its product. The gateway has send rights on `orders`, the Logic App has receive rights there and publish rights on the custom topic, and the Event Grid identity has send rights on `notifications`. Authorize the workflow's managed identity to call the backend for `backendAudience`.
3. Implement `PUT <backendUrl>` with the supplied order JSON and `Idempotency-Key: <orderId>`. Atomically store the immutable request and its receipt with the business change. Repeated identical requests must return the same receipt. A reused ID with different content must fail. Return 200 or 201 only when fulfilled, with the original `orderId`, a nonempty `receiptId` and an ISO 8601 `completedAt`. Other statuses and malformed receipts cause abandonment. Process each request within the queue lock interval. Lock expiry also causes redelivery. [Service Bus lock and settlement](https://learn.microsoft.com/en-us/azure/service-bus-messaging/message-transfers-locks-settlement)
4. The workflow handles one order per minute in this starter. Both the business call and completion publication are at least once. A lost settlement acknowledgement can produce repeated Event Grid deliveries. Each consumer should record the stable event ID in the same transaction as its own business effect. Monitor failed workflow runs, expired messages and both queues' dead-letter counts. Event Grid retries delivery for up to 24 hours or 30 attempts. Configure a delivery dead-letter destination if retention after that limit is required.

## Verify in Azure

Submit a disposable order containing a unique `orderId`, an uppercase `sku` and an integer `quantity` from 1 to 10,000. Keep the subscription key in the client environment.

```sh
curl -i "https://<gateway>.azure-api.net/enterprise/orders" -H "Ocp-Apim-Subscription-Key: $ORDER_API_KEY" -H "Content-Type: application/json" -d '{"orderId":"trip-701","sku":"PASS-7","quantity":2}'
```

Check for HTTP 202, one durable business record, a successful workflow run, and a completion in `notifications` with the order ID and matching receipt. Repeat the same request. The business effect and consumer record should each remain single. In a test deployment, make the backend unavailable for one attempt. Confirm that the failed call produces no event, then restore the backend and check redelivery. For a permanently rejected order, check the source queue's dead-letter subqueue after its maximum delivery count. Hosted authentication, APIM policy execution and broker-to-Event Grid delivery require this deployment check.

## Repeat the local exercise

Run `python tests/validate.py --bicep <bicep>` for both configured deployment snapshots and `terraform test` in each initialized Terraform variant. The following runs a separate, disposable AMQP broker process on loopback with the emitted workflow action definitions. Install Python with `azure-servicebus==7.15.0` and `jsonschema==4.26.0`, the .NET 10 runtime and AlmostServiceBus CLI 0.8.2. Install the CLI using `dotnet tool install --tool-path <tools> AlmostServiceBus.Tool --version 0.8.2` if using the .NET SDK. Then run `python tests/test_flow.py --emulator <path-to-almost-servicebus>`. [AlmostServiceBus emulator](https://github.com/gkinsman/AlmostServiceBus)

The loopback gateway checks the published OpenAPI schema. A fixture executes the shipped HTTP/JSON actions against an AMQP bridge, a transactional SQLite back end and an Event Grid collector. The test exercises broker redelivery after backend failure, publication failure and a lost settlement acknowledgement. Three identical completion deliveries create one consumer record and one fulfilment. A conflicting order reaches the broker's dead-letter subqueue.
