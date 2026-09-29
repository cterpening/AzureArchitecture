# Architecture — Azure Key Vault Advanced

## Pattern
Production-hardened Key Vault with HSM, private access, and RBAC.

## Key Design Decisions

1. **Premium SKU** — HSM-backed keys (FIPS 140-2 Level 2)
2. **Purge protection** — prevents accidental permanent deletion
3. **90-day soft delete** — maximum retention
4. **RBAC authorization** — no legacy access policies
5. **Network deny-all** — access only via private endpoint
6. **AzureServices bypass** — allow Azure resource access
