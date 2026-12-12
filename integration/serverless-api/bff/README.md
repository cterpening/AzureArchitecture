# Authorize a browser session with API Management

Open `/bff/app` on the gateway to sign in, request a JSON profile and sign out. The sample hosts its small SPA on the gateway so the browser, callback and API share an HTTPS origin. The architecture article also illustrates separate static hosting behind a common origin. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/web-apps/guides/security/secure-single-page-application-authorization)

| Request | Gateway behavior |
| --- | --- |
| `GET /bff/auth/login` | Generates a state, a browser binding and an S256 PKCE verifier. It caches the binding and verifier for five minutes, sets a Secure, HttpOnly, SameSite=Lax correlation cookie and redirects to the configured tenant. |
| `GET /bff/auth/callback` | Matches the state and browser, consumes the cache entry and redeems the authorization code with the verifier and the confidential client credential. It returns a new encrypted, authenticated session cookie and clears the correlation cookie. |
| `GET /bff/profile` | Verifies the cookie MAC, decrypts the access token and checks the session expiry. It calls the configured profile API with the bearer token and returns the JSON object. The upstream enforces the audience and delegated scope. |
| `POST /bff/auth/logout` | Checks the same-origin request and clears the browser session. A later sign-in can reuse Entra single sign-on. |

The host-only session cookie uses `Secure; HttpOnly; SameSite=Strict; Path=/` and the Fernet envelope with independent AES and HMAC keys. Sessions expire after at most 20 minutes, or 30 seconds before the access token expires, whichever comes first. Browser logout clears this cookie. Immediate revocation of every issued copy requires server-side session state or an upstream revocation check. The callback rejects an envelope over 3,800 characters. Verify representative Entra token sizes and keep delegated permissions and optional claims small. [APIM expressions](https://learn.microsoft.com/en-us/azure/api-management/api-management-policy-expressions)

## Connect a tenant and a protected API

1. Choose the gateway's exact HTTPS origin. Register a single-tenant confidential **Web** app in Entra with the redirect URI `https://<gateway>/bff/auth/callback`. Grant consent to the downstream API's delegated profile scope. Supply a fixed HTTPS GET endpoint that validates the access token and returns a JSON object.
2. Prepare a dedicated RBAC-enabled Azure Key Vault reachable from the gateway's system-assigned identity. Store the web-client secret and a separate standard Base64-encoded 32-byte cryptographic random key. Pass the vault resource ID, vault URL and the two secret names to IaC. Both formats grant the gateway **Key Vault Secrets User** on this vault and reference the secrets without versions. The deployment identity needs permission to assign this role. Allow role propagation and confirm both named values resolve in APIM. Key rotation invalidates sessions sealed with the old key once APIM picks up the new value. Keep secrets, cookies and access tokens out of request traces. [Key Vault integration](https://learn.microsoft.com/en-us/azure/api-management/api-management-howto-properties?tabs=azure-portal)
3. Configure a gateway tier with an internal cache, such as the starter's Developer tier. Login and callback must use the same regional cache. Keep the gateway reachable over HTTPS and allow it to reach the identity and profile endpoints. In production select an appropriate service tier and configure the gateway's TLS certificate and DNS if using a custom domain. [Gateway caching](https://learn.microsoft.com/en-us/azure/api-management/cache-store-value-policy)
4. For **Bicep** or **AVM Bicep**, pass the following parameter along with the starter's publisher name and email. For native or AVM **Terraform**, set the equivalent `spa_bff` object in your tfvars. Its keys in the order shown are `tenant_id`, `client_id`, `scope`, `public_origin`, `upstream_url`, `vault_id`, `vault_url`, `client_secret_name` and `cookie_key_name`. Use your normal deployment process. Leaving the object unset keeps the starter's default deployment.

```bicep
param spaBff = {
  tenantId: '<directory-guid>'
  clientId: '<web-client-guid>'
  scope: 'api://<protected-api-client-id>/profile.read'
  publicOrigin: 'https://<gateway>'
  upstreamUrl: 'https://<protected-api>/profile'
  vaultId: '/subscriptions/<subscription>/resourceGroups/<group>/providers/Microsoft.KeyVault/vaults/<vault>'
  vaultUrl: 'https://<vault>.vault.azure.net/'
  clientSecretName: 'web-client-secret'
  cookieKeyName: 'browser-cookie-key'
}
```

For live acceptance, visit `/bff/app`, sign in with an authorized tenant user, load a profile and confirm the upstream receives the delegated identity. Then sign out and request the profile again. Expect HTTP 401. Check browser developer tools for cookie flags, local storage and session storage. The gateway's policy validator, real Entra consent and conditional access, Key Vault connectivity, downstream token validation and real profile contents need a deployed gateway and a tenant.

## Reproduce the local checks

From the starter directory, use Python 3.11+, PowerShell 7 (`pwsh` on PATH), the Bicep CLI and Terraform.

```shell
python -m pip install requests cryptography playwright
python -m playwright install chromium
python bff/tests/test_browser.py
python bff/tests/test_templates.py --bicep bicep
terraform -chdir=terraform init
terraform -chdir=terraform test
terraform -chdir=AVM_Terraform init
terraform -chdir=AVM_Terraform test
```

The browser check compiles the gateway XML's C# expressions and serves them over loopback HTTPS. Chromium completes the flow against a local PKCE identity fixture and calls a separate protected API. The check independently decrypts the session using a Fernet implementation, verifies the browser cannot read it from JavaScript and exercises logout and server-enforced expiry. The infrastructure tests check both configured Bicep snapshots, the native and AVM Terraform plans, secret references and all six APIM policies.
