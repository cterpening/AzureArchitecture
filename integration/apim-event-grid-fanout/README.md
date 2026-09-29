# Multi-region APIM + Event Grid (Fanout)

Pattern #248 — Deploy an API Management gateway that publishes events to an Event Grid topic, which fans out to multiple webhook subscribers.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_api_management` | APIM Developer SKU with MSI |
| `azurerm_eventgrid_topic` | Custom Event Grid topic |
| `azurerm_eventgrid_event_subscription` × 2 | Webhook subscribers (fanout) |

## Notes

- APIM publishes events to Event Grid via the `EventGrid` policy (send-event action)
- Event Grid fans out to all subscriptions simultaneously
- Replace webhook URLs with actual Function/Logic App/Service Bus endpoints
- Developer SKU used for validation — use Premium for production multi-region APIM
