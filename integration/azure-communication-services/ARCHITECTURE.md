# Architecture — Azure Communication Services

## Pattern
Programmable multi-channel communications platform for applications.

## Key Design Decisions

1. **Global resource** — ACS location is always `global`; data at rest in `United States`
2. **SDK-first** — .NET, JS, Python, Java SDKs for integration
3. **Channels**: SMS (Azure Numbers), Email (ACS Email), Chat, Voice/Video
4. **Teams interop** — Teams calling/chat integration supported
5. **Event Grid integration** — SMS delivery receipts, call status events
