# Architecture — Azure API Management Developer Portal

## Pattern
Managed API gateway with built-in developer portal for API lifecycle management.

## Key Design Decisions

1. **Developer SKU** — dev/test; use Standard/Premium for production
2. **System identity** — for Key Vault cert access and backend auth
3. **Developer portal** — customizable self-service API catalog
4. **Policies** — JWT validation, rate limiting, caching at gateway level
