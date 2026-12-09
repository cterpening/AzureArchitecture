using Azure.Messaging.ServiceBus;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.Logging;
using System.Text.Json;

namespace EventDrivenFunctions;

public class ServiceBusProcessor
{
    private readonly ILogger<ServiceBusProcessor> _logger;

    public ServiceBusProcessor(ILogger<ServiceBusProcessor> logger)
    {
        _logger = logger;
    }

    [Function("ServiceBusOrderProcessor")]
    public async Task ProcessOrder(
        [ServiceBusTrigger("%OrderTopic%", "%OrderSubscription%", Connection = "ServiceBusConnection", AutoCompleteMessages = false)]
        ServiceBusReceivedMessage message,
        ServiceBusMessageActions messageActions)
    {
        var correlationId = message.CorrelationId ?? Guid.NewGuid().ToString();

        using (_logger.BeginScope(new Dictionary<string, object>
        {
            ["CorrelationId"] = correlationId,
            ["MessageId"] = message.MessageId,
            ["DeliveryCount"] = message.DeliveryCount
        }))
        {
            try
            {
                _logger.LogInformation(
                    "Processing Service Bus message: MessageId={MessageId}, DeliveryCount={DeliveryCount}",
                    message.MessageId,
                    message.DeliveryCount);

                // Deserialize message body
                var messageBody = message.Body.ToString();
                var order = JsonSerializer.Deserialize<OrderMessage>(messageBody);

                if (order == null)
                {
                    _logger.LogWarning("Failed to deserialize message body");
                    await messageActions.DeadLetterMessageAsync(
                        message,
                        deadLetterReason: "DeserializationFailed",
                        deadLetterErrorDescription: "Unable to deserialize message body");
                    return;
                }

                // Idempotency check (implement based on your requirements)
                if (await IsAlreadyProcessedAsync(order.OrderId))
                {
                    _logger.LogInformation("Order {OrderId} already processed, skipping", order.OrderId);
                    await messageActions.CompleteMessageAsync(message);
                    return;
                }

                // Process the order
                await ProcessOrderAsync(order, correlationId);

                // Mark message as complete
                await messageActions.CompleteMessageAsync(message);

                _logger.LogInformation("Successfully processed message: {MessageId}", message.MessageId);
            }
            catch (JsonException ex)
            {
                _logger.LogError(ex, "Failed to deserialize message: {MessageId}", message.MessageId);
                
                // Move to dead-letter queue for invalid messages
                await messageActions.DeadLetterMessageAsync(
                    message,
                    deadLetterReason: "DeserializationFailed",
                    deadLetterErrorDescription: ex.Message);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error processing message: {MessageId}", message.MessageId);

                // Check delivery count and dead-letter if exceeded
                if (message.DeliveryCount >= 3)
                {
                    _logger.LogWarning(
                        "Message {MessageId} exceeded max delivery attempts, moving to dead-letter",
                        message.MessageId);
                    
                    await messageActions.DeadLetterMessageAsync(
                        message,
                        deadLetterReason: "MaxDeliveryAttemptsExceeded",
                        deadLetterErrorDescription: ex.Message);
                }
                else
                {
                    // Abandon message for retry
                    await messageActions.AbandonMessageAsync(message);
                }
            }
        }
    }

    [Function("ServiceBusEventProcessor")]
    public async Task ProcessEvent(
        [ServiceBusTrigger("%EventTopic%", "%EventSubscription%", Connection = "ServiceBusConnection", AutoCompleteMessages = false)]
        ServiceBusReceivedMessage message,
        ServiceBusMessageActions messageActions)
    {
        var correlationId = message.CorrelationId ?? Guid.NewGuid().ToString();

        using (_logger.BeginScope(new Dictionary<string, object>
        {
            ["CorrelationId"] = correlationId,
            ["MessageId"] = message.MessageId
        }))
        {
            try
            {
                _logger.LogInformation("Processing event message: {MessageId}", message.MessageId);

                var messageBody = message.Body.ToString();
                var eventMessage = JsonSerializer.Deserialize<EventMessage>(messageBody);

                if (eventMessage == null)
                {
                    _logger.LogWarning("Failed to deserialize event message");
                    await messageActions.DeadLetterMessageAsync(
                        message,
                        deadLetterReason: "DeserializationFailed",
                        deadLetterErrorDescription: "Unable to deserialize message body");
                    return;
                }

                await ProcessEventAsync(eventMessage, correlationId);
                await messageActions.CompleteMessageAsync(message);

                _logger.LogInformation("Successfully processed event message: {MessageId}", message.MessageId);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error processing event message: {MessageId}", message.MessageId);

                if (message.DeliveryCount >= 3)
                {
                    await messageActions.DeadLetterMessageAsync(
                        message,
                        deadLetterReason: "ProcessingFailed",
                        deadLetterErrorDescription: ex.Message);
                }
                else
                {
                    await messageActions.AbandonMessageAsync(message);
                }
            }
        }
    }

    [Function("DeadLetterProcessor")]
    public async Task ProcessDeadLetter(
        [ServiceBusTrigger("%OrderTopic%", "%OrderSubscription%/$DeadLetterQueue", Connection = "ServiceBusConnection", AutoCompleteMessages = false)]
        ServiceBusReceivedMessage message,
        ServiceBusMessageActions messageActions)
    {
        _logger.LogWarning(
            "Processing dead-letter message: MessageId={MessageId}, DeadLetterReason={Reason}, DeadLetterErrorDescription={Description}",
            message.MessageId,
            message.DeadLetterReason,
            message.DeadLetterErrorDescription);

        try
        {
            // Implement dead-letter handling logic
            // Examples:
            // - Log to monitoring system
            // - Send alert
            // - Store in database for manual review
            // - Attempt reprocessing with different logic

            var messageBody = message.Body.ToString();
            _logger.LogInformation("Dead-letter message body: {Body}", messageBody);

            // Complete the dead-letter message after processing
            await messageActions.CompleteMessageAsync(message);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Error processing dead-letter message: {MessageId}", message.MessageId);
            // Abandon to retry dead-letter processing
            await messageActions.AbandonMessageAsync(message);
        }
    }

    private async Task ProcessOrderAsync(OrderMessage order, string correlationId)
    {
        _logger.LogInformation(
            "Processing order: OrderId={OrderId}, Status={Status}, CorrelationId={CorrelationId}",
            order.OrderId,
            order.Status,
            correlationId);

        // Implement your business logic here
        // Examples:
        // - Update database
        // - Call external APIs
        // - Publish events
        // - Send notifications

        // Simulate processing
        await Task.Delay(100);

        // Example: Record processing
        await RecordProcessingAsync(order.OrderId);
    }

    private async Task ProcessEventAsync(EventMessage eventMessage, string correlationId)
    {
        _logger.LogInformation(
            "Processing event: EventType={EventType}, EntityId={EntityId}, CorrelationId={CorrelationId}",
            eventMessage.EventType,
            eventMessage.EntityId,
            correlationId);

        // Implement event processing logic
        await Task.Delay(100);
    }

    private async Task<bool> IsAlreadyProcessedAsync(string orderId)
    {
        // Implement idempotency check
        // Examples:
        // - Check database for processing record
        // - Check distributed cache
        // - Use deduplication store

        await Task.CompletedTask;
        return false;
    }

    private async Task RecordProcessingAsync(string orderId)
    {
        // Record that this order has been processed
        // For idempotency tracking
        await Task.CompletedTask;
    }
}

// Message models
public record OrderMessage
{
    public string OrderId { get; init; } = string.Empty;
    public string Status { get; init; } = string.Empty;
    public DateTime Timestamp { get; init; }
    public Dictionary<string, object>? Metadata { get; init; }
}

public record EventMessage
{
    public string EventType { get; init; } = string.Empty;
    public string EntityId { get; init; } = string.Empty;
    public DateTime Timestamp { get; init; }
    public Dictionary<string, object>? Data { get; init; }
}

// Made with Bob
