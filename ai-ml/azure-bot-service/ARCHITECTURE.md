# Architecture: Azure Bot Service

## Design Decisions

### Bot Channels Registration
A Bot Channels Registration (`kind = "registration"`) connects an externally-hosted bot backend to Bot Framework channels. The bot logic runs in your own service (Azure Functions, App Service, container); the Bot Service handles channel routing and authentication.

### Microsoft App ID Requirement
Bot Service requires an Azure AD app registration. The app ID and secret authenticate the Bot Framework middleware. Create the AAD app before deploying: `az ad app create --display-name "MyBot"`.

### F0 SKU
F0 is the free tier (10,000 messages/month, Teams only). Use S1 for all channels and unlimited messages in production.

## Bot Framework Architecture

```
User (Teams / Webchat / Slack)
   │  Message
   ▼
Bot Service (bot-bot-dev)
   │  Channels registration + routing
   │  Auth: Microsoft App ID / Secret
   ▼
Bot Backend Endpoint (Azure Function / App Service)
   │  POST /api/messages
   │  Bot Framework SDK processes turn
   ├─ Understands intent (LUIS / CLU)
   ├─ Calls backend APIs (Cognitive Services, DB, etc.)
   └─ Returns response → Bot Service → User

App Insights ← Telemetry (every turn, intent, error)
```

## Security Architecture

| Control | Implementation |
|---|---|
| Channel auth | Microsoft App ID + Secret (OAuth2) |
| User auth | OAuth2 sign-in cards (per channel) |
| Backend auth | Bearer token validation in middleware |
| Telemetry | App Insights (conversation data) |
| CAF tagging | All 6 mandatory tags applied |

## Channel Comparison

| Channel | F0 | S1 |
|---|---|---|
| Microsoft Teams | ✅ | ✅ |
| Web Chat | ✅ | ✅ |
| Slack | ❌ | ✅ |
| Telegram | ❌ | ✅ |
| Facebook Messenger | ❌ | ✅ |
| SMS (Twilio) | ❌ | ✅ |
