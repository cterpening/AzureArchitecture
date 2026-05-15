# Terraform Azurerm Patterns

- Prefer azurerm for first-class Azure resources and add azapi only where azurerm does not yet expose the needed surface.
- Keep naming and tagging consistent with the surrounding platform conventions.
- Prefer managed identity and Key Vault integration over shared secrets in variables.
- Keep provider aliases explicit when multiple subscriptions or tenants are involved.
- Call out where lifecycle settings or ignore_changes may hide real drift.
