# Azure ID Redaction

Treat these identifiers as sensitive or at least noisy by default when sharing prompts, logs, or screenshots:

- Subscription IDs
- Tenant IDs
- Object IDs and principal IDs
- Resource IDs copied from the portal
- Access tokens, SAS tokens, publish settings, and connection strings

## Guidance

- Mask identifiers unless the task genuinely depends on the exact value.
- Prefer placeholders such as `<subscription-id>` and `<tenant-id>` in docs and examples.
- Never commit `*.publishsettings` or raw exported portal artifacts.
