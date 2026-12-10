# Multimodal vision and language architecture

## Model Selection

For new deployments, this starter suggests **GPT-5.1** (`2025-11-13`) as a replacement for GPT-4o (`2024-11-20`). GPT-5.1 accepts text and images through Chat Completions. Microsoft lists both versions for regional Standard in East US, the starter’s default OpenAI region. Check the model offer and quota for the target subscription before deploying. [Model capabilities](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure#gpt-51) · [Regional availability](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure-region-availability?pivots=standard#standardregional)

Applications pass the **deployment name** in the API’s `model` field. The default name stays `gpt-4o` for existing clients, even when GPT-5.1 serves the requests. A new installation can choose `vision-chat`. Read the selected name from the Terraform output `openai_deployment_name` or the Bicep output `openAiDeploymentName`. [Configuration and examples](README.md)

For an existing deployment, explicitly pin the current model and version before upgrading the starter. Evaluate the candidate in a separate deployment using representative images and transcripts. Compare response accuracy, latency, token usage and cost before switching callers. Microsoft schedules the remaining applicable GPT-4o offerings for retirement on April 14, 2027, and GPT-5.1 for July 13, 2027. The quarterly review is due March 29, 2027. [Model inventory](../MODEL_INVENTORY.md) · [Microsoft retirement schedule](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule#azure-openai)

## APIM as AI Gateway

The starter provisions APIM and the three AI services. An application team can configure the gateway with these policies.

- **Single endpoint** for client applications
- **Key rotation** without client changes (API keys stored in KV, referenced as named values)
- **Rate limiting** per subscription to prevent runaway costs
- **Request logging** to Log Analytics for usage analytics and chargebacks
- **Mock responses** for dev/test environments

The following sketch routes traffic after the backends and named values have been configured.

```xml
<policies>
  <inbound>
    <choose>
      <when condition='@(context.Request.Url.Path.StartsWith("/vision"))'>
        <set-backend-service base-url="{{computer-vision-endpoint}}" />
      </when>
      <when condition='@(context.Request.Url.Path.StartsWith("/speech"))'>
        <set-backend-service base-url="{{speech-endpoint}}" />
      </when>
      <otherwise>
        <set-backend-service base-url="{{openai-endpoint}}" />
      </otherwise>
    </choose>
    <authentication-managed-identity resource="https://cognitiveservices.azure.com" />
  </inbound>
</policies>
```

## Image Input Patterns

| Pattern | When to use | Notes |
|---|---|---|
| Base64 data URL | An application has the image bytes locally | Include the image MIME type in the data URL. |
| HTTPS URL | The image is already in storage | Use a URL the Azure OpenAI service can read. |
| Blob pre-processing | Large scans or batches | Crop or resize only after checking that required text and features remain legible. |

Image limits and token usage depend on the selected model, image dimensions and detail setting. Compare the same sample images at the detail levels your model supports and use the measured token usage to estimate cost. [Vision request guidance](https://learn.microsoft.com/en-us/azure/foundry/openai/how-to/gpt-with-vision)

## Speech transcription and language analysis

```
Audio file (WAV/MP3/OGG)
  → Speech Service: transcription (real-time or batch)
  → Text transcript
  → Vision and language deployment for summarization, Q&A or action extraction
  → Structured JSON output
```

For meeting transcription with speaker diarization, use the Speech SDK.

```python
from azure.cognitiveservices.speech import SpeechConfig, AudioConfig
from azure.cognitiveservices.speech.transcription import ConversationTranscriber

# Use ConversationTranscriber for multi-speaker diarization
```

## Responsible AI Considerations

Evaluate multimodal models using representative inputs.

- **Privacy**: Images may contain faces, license plates, personal information — apply Azure AI Vision face blur or Content Safety before logging
- **Accuracy.** The model can describe objects that are absent. Compare critical descriptions with labeled examples.
- **Bias**: Object detection models may have demographic biases — test with diverse image sets
- **Content moderation.** Use Azure Content Safety to screen inputs before forwarding them to the model.

## Security Hardening Checklist

- [ ] Enable private endpoints for all Cognitive Services accounts
- [ ] Set `networkAcls.defaultAction = "Deny"` on all accounts
- [ ] Restrict APIM outbound to AI service private endpoints via VNet integration
- [ ] Rotate AI service keys on a 90-day schedule via Key Vault rotation policy
- [ ] Test the application's Content Safety policy against representative images and prompts

## References

- [Vision-enabled chat models](https://learn.microsoft.com/en-us/azure/foundry/openai/how-to/gpt-with-vision)
- [Azure AI Vision 4.0](https://learn.microsoft.com/en-us/azure/ai-services/computer-vision/overview-image-analysis)
- [Speech-to-text overview](https://learn.microsoft.com/en-us/azure/ai-services/speech-service/speech-to-text)
- [APIM AI gateway pattern](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-architecture)
