using Azure.Identity;
using Azure.Messaging;
using Azure.Storage.Blobs;
using Microsoft.Azure.Functions.Worker;
using System.Security.Cryptography;

namespace EventDrivenFunctions;

public class ArchiveEvent
{
    private readonly BlobContainerClient _archive;

    public ArchiveEvent()
    {
        var endpoint = Environment.GetEnvironmentVariable("ArchiveBlobEndpoint")
            ?? throw new InvalidOperationException("ArchiveBlobEndpoint must identify the archive storage account.");
        _archive = new BlobServiceClient(new Uri(endpoint), new DefaultAzureCredential())
            .GetBlobContainerClient("event-archive");
    }

    [Function(nameof(ArchiveEvent))]
    public Task Run([EventGridTrigger] CloudEvent message, CancellationToken cancellationToken)
    {
        // A redelivery overwrites the same blob. CloudEvents identifies an event by source and ID.
        var eventKey = BinaryData.FromObjectAsJson(new[] { message.Source, message.Id });
        var blobName = Convert.ToHexString(SHA256.HashData(eventKey.ToArray())) + ".json";
        return _archive.GetBlobClient(blobName).UploadAsync(
            BinaryData.FromObjectAsJson(message), overwrite: true, cancellationToken: cancellationToken);
    }
}
