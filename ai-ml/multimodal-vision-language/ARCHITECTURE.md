# Architecture Notes: Multi-Modal AI Vision + Language

## Model Selection

GPT-4o (`2024-11-20`) is the recommended model for multi-modal workloads in 2025:
- Natively accepts image URLs and base64-encoded images in the messages array
- Supports up to 20 images per request
- 128k context window — sufficient for multi-image document analysis
- Replaces the deprecated `gpt-4-vision-preview` model

**Do not use**: `gpt-4-vision-preview` (deprecated), `gpt-4-0314` (retired).

## APIM as AI Gateway

APIM sits in front of all three AI services to provide:
- **Single endpoint** for client applications
- **Key rotation** without client changes (API keys stored in KV, referenced as named values)
- **Rate limiting** per subscription to prevent runaway costs
- **Request logging** to Log Analytics for usage analytics and chargebacks
- **Mock responses** for dev/test environments

Routing policy sketch:
```xml
<policies>
  <inbound>
    <choose>
      <when condition="@(context.Request.Url.Path.StartsWith("/vision"))">
        <set-backend-service base-url="{{computer-vision-endpoint}}" />
      </when>
      <when condition="@(context.Request.Url.Path.StartsWith("/speech"))">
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
| Base64 inline | Small images (<5 MB), single request | No storage needed |
| URL reference | Images in public/SAS-authenticated storage | Lower token cost |
| Blob pre-processing | Large images, batch processing | Resize to ≤2048px before sending |

### Image size guidelines (GPT-4o)
- High detail mode: up to 2048×2048 px (768 tokens per image tile)
- Low detail mode: 85 tokens regardless of size — use for thumbnails/icons

## Speech-to-Text → GPT-4o Pipeline

```
Audio file (WAV/MP3/OGG)
  → Speech Service: transcription (real-time or batch)
  → Text transcript
  → GPT-4o: summarisation / Q&A / action extraction
  → Structured JSON output
```

For meeting transcription with speaker diarization:
```python
from azure.cognitiveservices.speech import SpeechConfig, AudioConfig
from azure.cognitiveservices.speech.transcription import ConversationTranscriber

# Use ConversationTranscriber for multi-speaker diarization
```

## Responsible AI Considerations

Multi-modal models introduce specific RAI risks:
- **Privacy**: Images may contain faces, license plates, personal information — apply Azure AI Vision face blur or Content Safety before logging
- **Hallucination**: GPT-4o may describe objects not present — validate critical outputs with Azure AI Vision detection
- **Bias**: Object detection models may have demographic biases — test with diverse image sets
- **Content moderation**: Use Azure Content Safety to screen inputs before forwarding to GPT-4o

## Security Hardening Checklist

- [ ] Enable private endpoints for all Cognitive Services accounts
- [ ] Set `networkAcls.defaultAction = "Deny"` on all accounts
- [ ] Restrict APIM outbound to AI service private endpoints via VNet integration
- [ ] Rotate AI service keys on a 90-day schedule via Key Vault rotation policy
- [ ] Enable Content Safety API in parallel with GPT-4o calls for production

## References

- [GPT-4o vision documentation](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/gpt-with-vision)
- [Azure AI Vision 4.0](https://learn.microsoft.com/en-us/azure/ai-services/computer-vision/overview-image-analysis)
- [Speech-to-text overview](https://learn.microsoft.com/en-us/azure/ai-services/speech-service/speech-to-text)
- [APIM AI gateway pattern](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-architecture)
