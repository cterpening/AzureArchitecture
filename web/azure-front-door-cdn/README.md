# Azure Front Door CDN

Pattern #213 — Azure Front Door Standard with CDN, origin group, and HTTPS-only routing.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_cdn_frontdoor_profile` | Front Door Standard profile |
| `azurerm_cdn_frontdoor_endpoint` | CDN endpoint |
| `azurerm_cdn_frontdoor_origin_group` | Origin group with load balancing |
| `azurerm_cdn_frontdoor_origin` | Backend origin |
| `azurerm_cdn_frontdoor_route` | HTTPS route |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
