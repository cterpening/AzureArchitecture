# Architecture — Microsoft Entra External ID (B2C)

## Overview

Microsoft Entra External ID (formerly Azure AD B2C) is a cloud CIAM (Customer Identity and Access Management) service. It provides white-label identity experiences for consumer and business-facing applications, including sign-up/sign-in, password reset, profile editing, MFA, and social identity providers.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────┐
│  Customer / End User                                        │
│  (browser / mobile app)                                     │
└──────────────────────────────┬──────────────────────────────┘
                               │ OIDC / SAML / OAuth2
                               ▼
┌─────────────────────────────────────────────────────────────┐
│  Azure AD B2C Tenant: myb2ctenant.onmicrosoft.com           │
│  SKU: PremiumP1                                             │
│                                                             │
│  ┌────────────────────────────────────────────────────────┐ │
│  │  User Flows / Custom Policies (IEF)                    │ │
│  │  - Sign-up / Sign-in                                   │ │
│  │  - Password reset                                      │ │
│  │  - Profile editing                                     │ │
│  │  - MFA (TOTP / phone)                                  │ │
│  └────────────────────────────────────────────────────────┘ │
│                                                             │
│  Identity Providers:                                        │
│  [Local accounts]  [Google]  [Facebook]  [SAML IdP]        │
└──────────────────────────────┬──────────────────────────────┘
                               │ JWT / ID token
                               ▼
┌─────────────────────────────────────────────────────────────┐
│  Application (App Service / SPA / API)                      │
│  Validates token with B2C JWKS endpoint                     │
└─────────────────────────────────────────────────────────────┘
```

## Components

### B2C Tenant
- Isolated Azure AD tenant for external identities
- Separate from the organization's corporate Azure AD
- PremiumP1 features: conditional access, custom attributes, MFA

### User Flows
- Built-in sign-up/sign-in, password reset, and profile edit flows
- Customizable page layouts with HTML/CSS branding

### Custom Policies (IEF)
- XML-based Identity Experience Framework for advanced CIAM scenarios
- Multi-step authentication, claims transformations, REST API calls

### Token Issuance
- Emits OIDC `id_token` and `access_token` (JWT)
- Applications validate tokens using published JWKS

## Security Controls

| Control | Implementation |
|---|---|
| MFA | TOTP or SMS (PremiumP1) |
| Conditional Access | PremiumP1 policies |
| Custom domain | Branded login URL (e.g., login.contoso.com) |
| Token encryption | RS256 signed JWTs |
| Data residency | Configurable (US / EU / AP / AU) |

## References

- [Microsoft Entra External ID overview](https://learn.microsoft.com/en-us/azure/active-directory-b2c/overview)
- [B2C user flows](https://learn.microsoft.com/en-us/azure/active-directory-b2c/user-flow-overview)
- [Custom policies (IEF)](https://learn.microsoft.com/en-us/azure/active-directory-b2c/custom-policy-overview)
