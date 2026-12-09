using System.Net;
using System.Text;
using System.Text.Json;
using Azure.Core.Serialization;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Azure.Functions.Worker.Http;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Moq;
using ServerlessApi.Examples;
using Xunit;

public class HttpTriggerTests
{
    private readonly HttpTrigger functions = new(NullLoggerFactory.Instance);

    private static HttpRequestData Request(string json)
    {
        var services = new ServiceCollection();
        services.Configure<WorkerOptions>(options => options.Serializer = new JsonObjectSerializer());
        var context = new Mock<FunctionContext>();
        context.SetupGet(ctx => ctx.InstanceServices).Returns(services.BuildServiceProvider());
        var response = new Mock<HttpResponseData>(context.Object);
        response.SetupAllProperties();
        response.Object.Body = new MemoryStream();
        response.Object.Headers = new HttpHeadersCollection();
        var request = new Mock<HttpRequestData>(context.Object);
        request.SetupGet(req => req.Body).Returns(new MemoryStream(Encoding.UTF8.GetBytes(json)));
        request.Setup(req => req.CreateResponse()).Returns(response.Object);
        return request.Object;
    }

    [Fact]
    public async Task DocumentedLowercasePayloadReturnsCreatedWithLocation()
    {
        var response = await functions.CreateItem(Request("""{"name":"test"}"""));
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        Assert.StartsWith("/api/items/", response.Headers.GetValues("Location").Single());
    }

    [Theory]
    [InlineData("")]
    [InlineData("{")]
    [InlineData("{}")]
    public async Task InvalidBodiesReturnBadRequestForCreateAndUpdate(string json)
    {
        Assert.Equal(HttpStatusCode.BadRequest, (await functions.CreateItem(Request(json))).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await functions.UpdateItem(Request(json), "1")).StatusCode);
    }

    [Fact]
    public async Task HealthReturnsJsonAndDeleteReturnsNoContent()
    {
        var health = await functions.HealthCheck(Request(""));
        Assert.Equal(HttpStatusCode.OK, health.StatusCode);
        health.Body.Position = 0;
        using var json = await JsonDocument.ParseAsync(health.Body);
        Assert.Equal("Healthy", json.RootElement.EnumerateObject()
            .Single(p => p.Name.Equals("status", StringComparison.OrdinalIgnoreCase)).Value.GetString());

        var deleted = await functions.DeleteItem(Request(""), "42");
        Assert.Equal(HttpStatusCode.NoContent, deleted.StatusCode);
        Assert.Equal(0, deleted.Body.Length);
    }
}
