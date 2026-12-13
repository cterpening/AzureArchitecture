# Microsoft Defender for Cloud

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #203 — Security posture management and threat protection with Microsoft Defender for Cloud.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_security_center_workspace` | Log Analytics workspace assignment |
| `azurerm_security_center_contact` | Security alert contacts |
| `azurerm_log_analytics_workspace` | Centralized security logs |

## Usage

The native starter requires Terraform 1.11.0 or later and pins AzureRM 5.16.0. Set `ARM_SUBSCRIPTION_ID` to the intended subscription. The security contact uses `default1`, the name AzureRM 3.117.1 supplied when it was omitted. [Previous provider default](https://github.com/hashicorp/terraform-provider-azurerm/blob/v3.117.1/internal/services/securitycenter/security_center_contact_resource.go#L38-L44) · [Current contact schema](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/website/docs/r/security_center_contact.html.markdown)

For an existing installation, save the state and dependency lock file, inspect `terraform state show azurerm_security_center_contact.main` in the native Terraform folder, and match the configured name to the last segment of the deployed contact ID. Renaming the contact forces replacement. Run `terraform init -upgrade` and review a refreshed plan for the same subscription, contact, recipient and notification flags, including the existing phone number. [Provider upgrade guide](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)


```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## AVM compatibility

**Bicep.** The original Bicep entry point does not deploy Microsoft.Security/securityContacts, Microsoft.Security/pricings.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Security/securityContacts, Microsoft.Security/pricings.

## Defender XDR and Sentinel integration

Connect approved signal sources and compare an incident with its original product alerts and the Sentinel workspace record. [Workspace setup and collector](xdr/README.md)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
