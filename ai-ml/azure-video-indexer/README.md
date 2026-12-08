# Azure Video Indexer

Pattern #182 — AI-powered video analysis with speech, faces, topics, and sentiment.

The Bicep template requires `storageAccountId`, the resource ID of an existing Standard general-purpose v2 storage account. Grant the Video Indexer account's system-assigned identity the Storage Blob Data Contributor role on that account. [Microsoft deployment guide](https://learn.microsoft.com/azure/azure-video-indexer/deploy-with-arm-template)

## Overview

Azure Video Indexer uses AI to extract insights from video and audio files: transcription, speaker identification, face detection, topic extraction, and sentiment analysis.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Video Indexer | `Microsoft.VideoIndexer/accounts` | Video AI |

## References

- [Azure Video Indexer overview](https://learn.microsoft.com/en-us/azure/azure-video-indexer/video-indexer-overview)
