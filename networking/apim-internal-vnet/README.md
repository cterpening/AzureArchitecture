# Azure API Management Internal VNet

Pattern #249 — Deploy APIM in Internal VNet mode, exposing the gateway only within a private subnet (no public endpoint).

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_virtual_network` | Private VNet |
| `azurerm_subnet` | APIM dedicated subnet |
| `azurerm_api_management` | APIM Developer, `virtual_network_type = "Internal"` |

## Notes
- Internal mode: gateway accessible only within VNet or ExpressRoute/VPN
- Developer SKU used for validation — use Premium for multi-region APIM
- Requires APIM subnet to have NSG with required rules pre-applied
