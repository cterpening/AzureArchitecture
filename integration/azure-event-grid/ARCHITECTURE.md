# Architecture — Azure Event Grid

## Pattern
Reactive event-driven architecture with publish-subscribe messaging.

## Key Design Decisions

1. **Custom topics** — application-defined events with custom schemas
2. **Storage queue endpoint** — durable message delivery
3. **Event subscriptions** — filter by event type and subject
4. **At-least-once delivery** — retry policy up to 24 hours
5. **Dead letter** — undeliverable events sent to storage
