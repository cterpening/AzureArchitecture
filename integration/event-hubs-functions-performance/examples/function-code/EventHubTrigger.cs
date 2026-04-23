using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading.Tasks;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.Logging;

namespace EventHubFunctionApp
{
    public class EventHubTrigger
    {
        private readonly ILogger<EventHubTrigger> _logger;

        public EventHubTrigger(ILogger<EventHubTrigger> logger)
        {
            _logger = logger;
        }

        [Function(nameof(EventHubTrigger))]
        public async Task Run(
            [EventHubTrigger("%EventHubName%", Connection = "EventHubConnection")] string[] events,
            FunctionContext context)
        {
            var logger = context.GetLogger(nameof(EventHubTrigger));
            
            logger.LogInformation($"Processing batch of {events.Length} events");

            // Process events in parallel for better performance
            var tasks = events.Select(async eventData =>
            {
                try
                {
                    // Your event processing logic here
                    await ProcessEventAsync(eventData);
                    
                    logger.LogInformation($"Successfully processed event: {eventData.Substring(0, Math.Min(50, eventData.Length))}...");
                }
                catch (Exception ex)
                {
                    logger.LogError(ex, $"Error processing event: {eventData.Substring(0, Math.Min(50, eventData.Length))}...");
                    // Consider implementing dead-letter queue or retry logic
                    throw;
                }
            });

            await Task.WhenAll(tasks);
            
            logger.LogInformation($"Completed processing batch of {events.Length} events");
        }

        private async Task ProcessEventAsync(string eventData)
        {
            // Simulate processing
            await Task.Delay(10);
            
            // Add your business logic here:
            // - Parse the event data
            // - Validate the data
            // - Transform the data
            // - Store in database
            // - Call other services
            // - etc.
        }
    }
}

// Made with Bob
