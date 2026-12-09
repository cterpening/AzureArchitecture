# External Entra application access

A workload in a designated Microsoft Entra tenant can use `POST /openai-entra/deployments/gpt-4o/chat/completions` without an APIM subscription key. The tenant can differ from the Azure OpenAI resource tenant. The external route accepts an app-only v2 access token for the gateway API, checks the calling application ID and requires the `Model.Invoke` application role. APIM removes incoming credentials and uses its system-assigned identity to call the account’s primary chat deployment. The existing subscription-authenticated `/openai` route remains available. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway-custom-authentication) · [APIM token validation](https://learn.microsoft.com/en-us/azure/api-management/validate-azure-ad-token-policy) · [Managed identity policy](https://learn.microsoft.com/en-us/azure/api-management/authentication-managed-identity-policy)

1. In the client tenant, register the gateway API as single-tenant. Use Application ID URI `api://<api-client-id>`, request v2 access tokens and add the `idtyp` optional access-token claim. Expose an enabled `Model.Invoke` app role with **Applications** as the allowed member type. [Optional claims](https://learn.microsoft.com/en-us/entra/identity-platform/optional-claims) · [Application roles](https://learn.microsoft.com/en-us/entra/identity-platform/howto-add-app-roles-in-apps)
2. Register the calling workload in that tenant, configure its federated credential and grant it the gateway API application role with admin consent. Use its application ID for `client_id`. The infrastructure parameters contain three application/tenant identifiers. Tokens, signing keys and app secrets stay outside the templates. [Workload identity federation](https://learn.microsoft.com/en-us/entra/workload-id/workload-identity-federation)
3. Add the external configuration to your normal [Terraform inputs](terraform/terraform.tfvars.example) or [Bicep parameters](bicep/parameters.example.json). Use the [starter preview commands](README.md#validate-and-preview). Both formats add one APIM API, a fixed chat operation, a validation policy and an account-scoped Cognitive Services OpenAI User grant for the gateway identity. The deployer needs role-assignment rights at that scope. The extra route shares the existing pricing tier and model capacity. [Terraform](terraform/external-auth.tf) · [Bicep](bicep/main.bicep) · [Authentication policy](entra-policy.xml)

```hcl
external_entra = {
  tenant_id = "<external-tenant-guid>"
  audience  = "<gateway-api-client-guid>"
  client_id = "<authorized-caller-client-guid>"
}
```

```bicep
param externalEntra = {
  tenantId: '<external-tenant-guid>'
  audience: '<gateway-api-client-guid>'
  clientId: '<authorized-caller-client-guid>'
}
```

### Call and verify

In a federated workload, configure `AZURE_TENANT_ID`, `AZURE_CLIENT_ID` and `AZURE_FEDERATED_TOKEN_FILE` for the caller. The application requests the gateway audience and submits the bearer token over HTTPS. APIM obtains a separate token in its own tenant for `https://cognitiveservices.azure.com`. The client needs no role on the model account. The new route has its own request and token limits. The existing per-subscription usage query covers the original route. [Client](examples/external_chat.py) · [Azure OpenAI built-in role](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/ai-machine-learning#cognitive-services-openai-user)

```sh
python -m pip install -r examples/requirements.txt
python -m unittest discover -s examples/tests -v
python examples/external_chat.py --gateway https://<gateway-host> --audience <gateway-api-client-guid> --prompt "Say hello"
```

The client unit tests exercise the requested scope, route, headers and rejection of redirects. Native Terraform mock plans and Bicep snapshots check the enabled and disabled resources, the required token claims, the account-scoped role and the dependencies that place the validation policy before the operation. These are local checks. In the target tenant, allow for RBAC propagation, verify a successful application request and verify that tokens missing the role or issued for another audience, client or tenant receive HTTP 401. Certificate authentication at APIM and third-party OIDC issuers are separate article variants.

### Adopt and remove

Use a fresh API name and path or review the existing API, operation and effective inherited policies before adoption. Additional operations or policies installed independently could expose a different upstream path. Terraform previews removal of the additional objects when `external_entra` returns to null. Incremental Bicep omits the objects on a fresh deployment with the null default. To retire a previously enabled Bicep route, remove the dedicated `azure-openai-entra` API and its account-level role assignment after verifying no other policy relies on that assignment. Revoke the external application role or disable the workload registration in the client tenant. [Base starter teardown](README.md#adopt-or-remove)
