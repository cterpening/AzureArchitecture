# Azure Applied AI Services

Pattern #217 — Azure Applied AI Services: Language + Computer Vision with system-assigned identity.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_cognitive_account` (language) | Text Analytics / Language Service |
| `azurerm_cognitive_account` (vision) | Computer Vision |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
