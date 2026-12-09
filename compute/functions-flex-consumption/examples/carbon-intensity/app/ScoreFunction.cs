using System.Net;
using System.Text.Json;
using Azure;
using Azure.Storage.Blobs;
using Azure.Storage.Blobs.Models;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Azure.Functions.Worker.Http;

namespace CarbonIntensity;

public class ScoreFunction(BlobServiceClient storage)
{
    private const int MaxBytes = 64 * 1024;

    [Function("ScoreMeasurement")]
    public async Task<HttpResponseData> Run(
        [HttpTrigger(AuthorizationLevel.Function, "put", Route = "measurements/{id:guid}")]
        HttpRequestData request, Guid id, CancellationToken cancellation)
    {
        var buffer = new byte[MaxBytes + 1];
        int length = await request.Body.ReadAtLeastAsync(buffer, buffer.Length, throwOnEndOfStream: false,
            cancellationToken: cancellation);
        if (length > MaxBytes)
            return request.CreateResponse(HttpStatusCode.RequestEntityTooLarge);

        var input = new BinaryData(buffer.AsMemory(0, length));
        Score score;
        try
        {
            var measurement = input.ToObjectFromJson<Measurement>(Measurement.Json);
            score = (measurement ?? throw new ArgumentException("Supply a measurement object.")).Calculate();
        }
        catch (Exception error) when (error is ArgumentException or JsonException or OverflowException)
        {
            var invalid = request.CreateResponse(HttpStatusCode.BadRequest);
            await invalid.WriteStringAsync(error.Message);
            return invalid;
        }

        var key = $"{id:D}.json";
        var raw = storage.GetBlobContainerClient("measurements").GetBlobClient(key);
        if (!await CreateBlob(raw, input, cancellation))
        {
            var existing = await raw.DownloadContentAsync(cancellation);
            if (!existing.Value.Content.ToMemory().Span.SequenceEqual(input.ToMemory().Span))
                return request.CreateResponse(HttpStatusCode.Conflict);
        }

        // A retry after the raw write can finish the score write without overwriting either record.
        var scores = storage.GetBlobContainerClient("scores").GetBlobClient(key);
        var report = BinaryData.FromObjectAsJson(score, Measurement.Json);
        bool created = await CreateBlob(scores, report, cancellation);
        var response = request.CreateResponse(created ? HttpStatusCode.Created : HttpStatusCode.OK);
        response.Headers.Add("Content-Type", "application/json");
        // Return the persisted result on replay, including records created by an earlier release.
        var body = created ? report : (await scores.DownloadContentAsync(cancellation)).Value.Content;
        await response.Body.WriteAsync(body.ToMemory(), cancellation);
        return response;
    }

    private static async Task<bool> CreateBlob(BlobClient blob, BinaryData data, CancellationToken cancellation)
    {
        try
        {
            await blob.UploadAsync(data, new BlobUploadOptions
            {
                Conditions = new BlobRequestConditions { IfNoneMatch = ETag.All },
                HttpHeaders = new BlobHttpHeaders { ContentType = "application/json" }
            }, cancellation);
            return true;
        }
        catch (RequestFailedException error) when (error.ErrorCode is "BlobAlreadyExists" or "ConditionNotMet")
        {
            return false;
        }
    }
}
