# Microsoft Entra External ID (B2C) — Customer Identity

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

The B2C settings in this starter require an existing Azure AD B2C customer and tenant. New customers have been unable to purchase B2C since May 1, 2025. New customer-identity projects should use Microsoft Entra External ID and configure the issuer, user flows and application registrations for that tenant. [Microsoft B2C FAQ](https://learn.microsoft.com/en-us/azure/active-directory-b2c/faq)

## Summary

Customer identity and access management (CIAM) pattern using Microsoft Entra External ID (Azure AD B2C). Provisions the relying party application infrastructure (App Service, Key Vault, Application Insights) that integrates with a B2C tenant for consumer authentication.

## Source

[Microsoft Entra External ID overview](https://learn.microsoft.com/en-us/azure/active-directory-b2c/overview)

## Category

`security`

## Implementation Status

✅ Implemented — Terraform + Bicep

> **Note**: Azure AD B2C tenant itself must be created via the Azure portal — it cannot be fully provisioned via Terraform/ARM. This pattern provisions all surrounding Azure infrastructure.

## Architecture Overview

- **Azure AD B2C Tenant** — consumer identity store (portal-provisioned)
- **App Service** (Linux Node.js 24) — relying party web application
- **Key Vault** — stores B2C client secret, accessed via App MSI
- **Application Insights** — telemetry for the app
- **Log Analytics** — workspace-based App Insights

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_linux_web_app` | Relying party app consuming B2C tokens |
| `azurerm_service_plan` | Linux B1 App Service Plan |
| `azurerm_key_vault` | B2C client secret storage |
| `azurerm_application_insights` | App telemetry |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Prerequisites

1. Azure AD B2C tenant created via Azure portal
2. Application registration in B2C tenant
3. Sign-in/Sign-up user flow created (`B2C_1_SignInSignUp`)

## B2C Tenant Setup (Portal)

1. Go to Azure Portal → Create a resource → Azure Active Directory B2C
2. Create new B2C tenant with domain `<name>.onmicrosoft.com`
3. Register a new application → note the **Application (client) ID**
4. Create user flow: Identity → User flows → New user flow → Sign up and sign in
5. Note the tenant domain and flow name

## Usage

```bash
cd security/entra-external-id-b2c/terraform
terraform init
terraform apply \
  -var="project_name=myapp" \
  -var="b2c_tenant_name=mytenant.onmicrosoft.com" \
  -var="b2c_client_id=<app-registration-client-id>"
```

## Customization

- Add custom domains to B2C for branded login pages
- Implement custom policies (Identity Experience Framework) for advanced flows
- Add social identity providers (Google, Facebook) in B2C portal

## Operational Considerations

- B2C provides up to 50,000 MAU free; pricing applies above that
- User flows support email/password, social, and MFA
- B2C custom policies allow full control over authentication journeys

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.41 | $12.41 | $148.92 |
| Including example usage | $0.86 | $26.24 | $314.88 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- B2C: free for first 50,000 MAU, then ~$0.0016/MAU
- App Service B1: ~$0.018/hour
- Key Vault and App Insights: minimal

## Security Considerations

- DataClassification: Confidential — handles consumer PII
- Client secret stored in Key Vault (not app settings directly)
- App MSI accesses KV — no embedded credentials
- Enable B2C conditional access for high-risk sign-ins

## Known Gaps

- B2C tenant creation and app registration are portal-only steps
- Custom email provider not configured
- MFA not enforced in default user flow

## Next Steps

- Configure custom domain for B2C
- Add social identity providers
- Implement conditional access policies in B2C
- Set up B2C custom email verification via SendGrid

## Runtime upgrade

Set `ARM_SUBSCRIPTION_ID` or configure an explicit subscription ID for AzureRM 4. Review the plan and test deployed code and dependencies on Node.js 24 before switching traffic.

## AVM compatibility

**Bicep.** The original Bicep entry point does not deploy Microsoft.AzureActiveDirectory/b2cDirectories.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.AzureActiveDirectory/b2cDirectories. The native starter hosts a sample relying-party application and consumes an externally supplied B2C tenant.
