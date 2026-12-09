# Azure Orbital Ground Station

Historical example. Azure Orbital Ground Station retired in 2024. The spacecraft resources below describe an existing design. Azure no longer offers this deployment path. [Microsoft retirement notice](https://azure.microsoft.com/en-us/updates?id=Azure-Orbital-Ground-Station-Retirement)

## Summary
Azure Orbital enables communication with low-Earth-orbit (LEO) satellites using Microsoft's global ground station network. This pattern registers a spacecraft with TLE data and configures an S-band downlink contact profile.

## Source
[Azure Orbital overview](https://learn.microsoft.com/en-us/azure/orbital/overview)

## Category
industry

## Status
✅ implemented

## Architecture Overview
A spacecraft resource is registered with its NORAD ID and two-line element (TLE) set. A downlink link is configured for S-band at 2250 MHz. After spacecraft approval, contact profiles and scheduled contacts enable telemetry downlink sessions.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_orbital_spacecraft` | Spacecraft registration (ISS, TLE, S-band link) |
| `azurerm_log_analytics_workspace` | Platform logging |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- Azure Orbital must be enabled in the subscription (contact Microsoft)
- Spacecraft must be approved before contacts can be scheduled

## Usage
```bash
cd industry/azure-orbital
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Replace TLE data with current ephemeris for the target satellite
- Add `azurerm_orbital_contact_profile` for scheduling downlink sessions
- Pipe downlink data to an Event Hub for real-time telemetry processing
