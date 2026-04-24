using Azure.Messaging;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.Logging;
using System.Text.Json;

namespace EventDrivenFunctions;

public class EventGridProcessor
{
    private readonly ILogger<EventGridProcessor> _logger;

    public EventGridProcessor(ILogger<EventGridProcessor> logger)
    {
        _logger = logger;
    }

    [Function("EventGridProcessor")]
    public async Task Run(
        [EventGridTrigger] CloudEvent cloudEvent)
    {
        var correlationId = cloudEvent.ExtensionAttributes?.ContainsKey("correlationid") == true
            ? cloudEvent.ExtensionAttributes["correlationid"]?.ToString()
            : Guid.NewGuid().ToString();

        using (_logger.BeginScope(new Dictionary<string, object>
        {
            ["CorrelationId"] = correlationId,
            ["EventId"] = cloudEvent.Id,
            ["EventType"] = cloudEvent.Type
        }))
        {
            try
            {
                _logger.LogInformation(
                    "Processing event: Id={EventId}, Type={EventType}, Source={Source}, Subject={Subject}",
                    cloudEvent.Id,
                    cloudEvent.Type,
                    cloudEvent.Source,
                    cloudEvent.Subject);

                // Deserialize event data
                var eventData = cloudEvent.Data?.ToString();
                if (string.IsNullOrEmpty(eventData))
                {
                    _logger.LogWarning("Event data is empty");
                    return;
                }

                // Process based on event type
                switch (cloudEvent.Type)
                {
                    case "OrderCreated":
                        await ProcessOrderCreatedAsync(eventData, correlationId);
                        break;

                    case "OrderUpdated":
                        await ProcessOrderUpdatedAsync(eventData, correlationId);
                        break;

                    case "OrderCancelled":
                        await ProcessOrderCancelledAsync(eventData, correlationId);
                        break;

                    default:
                        _logger.LogInformation("Unhandled event type: {EventType}", cloudEvent.Type);
                        break;
                }

                _logger.LogInformation("Successfully processed event: {EventId}", cloudEvent.Id);
            }
            catch (JsonException ex)
            {
                _logger.LogError(ex, "Failed to deserialize event data for event: {EventId}", cloudEvent.Id);
                throw;
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error processing event: {EventId}", cloudEvent.Id);
                throw;
            }
        }
    }

    private async Task ProcessOrderCreatedAsync(string eventData, string correlationId)
    {
        _logger.LogInformation("Processing OrderCreated event with correlation: {CorrelationId}", correlationId);

        var order = JsonSerializer.Deserialize<OrderCreatedEvent>(eventData);
        if (order == null)
        {
            _logger.LogWarning("Failed to deserialize OrderCreated event");
            return;
        }

        // Implement your business logic here
        // Example: Validate order, check inventory, send notification, etc.
        
        _logger.LogInformation(
            "Order created: OrderId={OrderId}, CustomerId={CustomerId}, Amount={Amount}",
            order.OrderId,
            order.CustomerId,
            order.Amount);

        // Simulate processing
        await Task.Delay(100);

        // Example: Publish follow-up event
        // await _eventPublisher.PublishAsync(new OrderValidatedEvent { ... });
    }

    private async Task ProcessOrderUpdatedAsync(string eventData, string correlationId)
    {
        _logger.LogInformation("Processing OrderUpdated event with correlation: {CorrelationId}", correlationId);

        var order = JsonSerializer.Deserialize<OrderUpdatedEvent>(eventData);
        if (order == null)
        {
            _logger.LogWarning("Failed to deserialize OrderUpdated event");
            return;
        }

        _logger.LogInformation("Order updated: OrderId={OrderId}, Status={Status}", order.OrderId, order.Status);

        await Task.Delay(100);
    }

    private async Task ProcessOrderCancelledAsync(string eventData, string correlationId)
    {
        _logger.LogInformation("Processing OrderCancelled event with correlation: {CorrelationId}", correlationId);

        var order = JsonSerializer.Deserialize<OrderCancelledEvent>(eventData);
        if (order == null)
        {
            _logger.LogWarning("Failed to deserialize OrderCancelled event");
            return;
        }

        _logger.LogInformation("Order cancelled: OrderId={OrderId}, Reason={Reason}", order.OrderId, order.Reason);

        await Task.Delay(100);
    }
}

// Event models
public record OrderCreatedEvent
{
    public string OrderId { get; init; } = string.Empty;
    public string CustomerId { get; init; } = string.Empty;
    public decimal Amount { get; init; }
    public DateTime CreatedAt { get; init; }
}

public record OrderUpdatedEvent
{
    public string OrderId { get; init; } = string.Empty;
    public string Status { get; init; } = string.Empty;
    public DateTime UpdatedAt { get; init; }
}

public record OrderCancelledEvent
{
    public string OrderId { get; init; } = string.Empty;
    public string Reason { get; init; } = string.Empty;
    public DateTime CancelledAt { get; init; }
}

// Made with Bob
