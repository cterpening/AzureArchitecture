using Azure.Identity;
using Azure.Storage.Blobs;
using Microsoft.Azure.Functions.Worker.Builder;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

var builder = FunctionsApplication.CreateBuilder(args);
builder.Services.AddSingleton(_ =>
{
    var endpoint = builder.Configuration["SCI_STORAGE_BLOB_ENDPOINT"];
    if (!string.IsNullOrWhiteSpace(endpoint))
        return new BlobServiceClient(new Uri(endpoint), new ManagedIdentityCredential(ManagedIdentityId.SystemAssigned));
    if (builder.Environment.IsDevelopment() && builder.Configuration["SCI_USE_AZURITE"] == "true")
        return new BlobServiceClient(builder.Configuration["AzureWebJobsStorage"] ?? "UseDevelopmentStorage=true");
    throw new InvalidOperationException("Set SCI_STORAGE_BLOB_ENDPOINT for the measurements and scores account.");
});
builder.Build().Run();
