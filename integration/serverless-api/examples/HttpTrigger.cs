using Microsoft.Azure.Functions.Worker;
using Microsoft.Azure.Functions.Worker.Http;
using Microsoft.Extensions.Logging;
using System.Net;
using System.Text.Json;

namespace ServerlessApi.Examples
{
    public class HttpTrigger
    {
        private readonly ILogger _logger;
        private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);

        private static async Task<Item?> ReadItem(HttpRequestData request)
        {
            try
            {
                return await JsonSerializer.DeserializeAsync<Item>(request.Body, JsonOptions);
            }
            catch (JsonException)
            {
                return null;
            }
        }

        public HttpTrigger(ILoggerFactory loggerFactory)
        {
            _logger = loggerFactory.CreateLogger<HttpTrigger>();
        }

        [Function("GetItems")]
        public async Task<HttpResponseData> GetItems(
            [HttpTrigger(AuthorizationLevel.Function, "get", Route = "items")] HttpRequestData req)
        {
            _logger.LogInformation("GetItems function processed a request.");

            var items = new[]
            {
                new { Id = 1, Name = "Item 1", Description = "First item" },
                new { Id = 2, Name = "Item 2", Description = "Second item" },
                new { Id = 3, Name = "Item 3", Description = "Third item" }
            };

            var response = req.CreateResponse(HttpStatusCode.OK);
            await response.WriteAsJsonAsync(items);
            return response;
        }

        [Function("GetItemById")]
        public async Task<HttpResponseData> GetItemById(
            [HttpTrigger(AuthorizationLevel.Function, "get", Route = "items/{id}")] HttpRequestData req,
            string id)
        {
            _logger.LogInformation($"GetItemById function processed a request for id: {id}");

            if (!int.TryParse(id, out int itemId))
            {
                var badResponse = req.CreateResponse(HttpStatusCode.BadRequest);
                await badResponse.WriteStringAsync("Invalid item ID");
                return badResponse;
            }

            var item = new { Id = itemId, Name = $"Item {itemId}", Description = $"Item with ID {itemId}" };

            var response = req.CreateResponse(HttpStatusCode.OK);
            await response.WriteAsJsonAsync(item);
            return response;
        }

        [Function("CreateItem")]
        public async Task<HttpResponseData> CreateItem(
            [HttpTrigger(AuthorizationLevel.Function, "post", Route = "items")] HttpRequestData req)
        {
            _logger.LogInformation("CreateItem function processed a request.");

            var item = await ReadItem(req);

            if (item == null || string.IsNullOrEmpty(item.Name))
            {
                var badResponse = req.CreateResponse(HttpStatusCode.BadRequest);
                await badResponse.WriteStringAsync("Invalid item data");
                return badResponse;
            }

            // In a real application, save to database here
            item.Id = new Random().Next(1000, 9999);
            item.CreatedAt = DateTime.UtcNow;

            var response = req.CreateResponse(HttpStatusCode.Created);
            response.Headers.Add("Location", $"/api/items/{item.Id}");
            await response.WriteAsJsonAsync(item, HttpStatusCode.Created);
            return response;
        }

        [Function("UpdateItem")]
        public async Task<HttpResponseData> UpdateItem(
            [HttpTrigger(AuthorizationLevel.Function, "put", Route = "items/{id}")] HttpRequestData req,
            string id)
        {
            _logger.LogInformation($"UpdateItem function processed a request for id: {id}");

            if (!int.TryParse(id, out int itemId))
            {
                var badResponse = req.CreateResponse(HttpStatusCode.BadRequest);
                await badResponse.WriteStringAsync("Invalid item ID");
                return badResponse;
            }

            var item = await ReadItem(req);

            if (item == null || string.IsNullOrEmpty(item.Name))
            {
                var badResponse = req.CreateResponse(HttpStatusCode.BadRequest);
                await badResponse.WriteStringAsync("Invalid item data");
                return badResponse;
            }

            // In a real application, update in database here
            item.Id = itemId;
            item.UpdatedAt = DateTime.UtcNow;

            var response = req.CreateResponse(HttpStatusCode.OK);
            await response.WriteAsJsonAsync(item);
            return response;
        }

        [Function("DeleteItem")]
        public async Task<HttpResponseData> DeleteItem(
            [HttpTrigger(AuthorizationLevel.Function, "delete", Route = "items/{id}")] HttpRequestData req,
            string id)
        {
            _logger.LogInformation($"DeleteItem function processed a request for id: {id}");

            if (!int.TryParse(id, out int itemId))
            {
                var badResponse = req.CreateResponse(HttpStatusCode.BadRequest);
                await badResponse.WriteStringAsync("Invalid item ID");
                return badResponse;
            }

            // In a real application, delete from database here

            var response = req.CreateResponse(HttpStatusCode.NoContent);
            return response;
        }

        [Function("HealthCheck")]
        public async Task<HttpResponseData> HealthCheck(
            [HttpTrigger(AuthorizationLevel.Anonymous, "get", Route = "health")] HttpRequestData req)
        {
            _logger.LogInformation("HealthCheck function processed a request.");

            var health = new
            {
                Status = "Healthy",
                Timestamp = DateTime.UtcNow,
                Version = "1.0.0"
            };

            var response = req.CreateResponse(HttpStatusCode.OK);
            await response.WriteAsJsonAsync(health);
            return response;
        }
    }

    public class Item
    {
        public int Id { get; set; }
        public string Name { get; set; } = string.Empty;
        public string Description { get; set; } = string.Empty;
        public DateTime CreatedAt { get; set; }
        public DateTime? UpdatedAt { get; set; }
    }
}

// Made with Bob
