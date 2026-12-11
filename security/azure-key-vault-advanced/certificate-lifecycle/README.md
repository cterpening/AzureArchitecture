# TLS certificate issuance and renewal

A dedicated Azure Automation account runs a Windows hybrid runbook against a private Key Vault and a nonintegrated Active Directory Certificate Services issuing CA. The runbook creates a pending Key Vault CSR, enrolls it with the designated CA template, validates the issued chain and merges it as a new vault version. Consumers using a versionless Key Vault secret URI can reload that certificate and private key together. The deployment targets Azure public cloud. [Reference architecture](https://learn.microsoft.com/azure/architecture/example-scenario/certificate-lifecycle/) · [Key Vault external issuer workflow](https://learn.microsoft.com/azure/key-vault/certificates/create-certificate-scenarios)

## Stage the worker

1. Reserve an existing subnet and a linked `privatelink.vaultcore.azure.net` private DNS zone reachable from the hybrid Windows machine. Supply their resource IDs in a copy of [config.example.json](config.example.json). Specify the exact certificate name and DNS SAN, a renewal window in days, the enterprise CA configuration, an auto-issuing server TLS template and the path to a locally installed trusted root PEM. Restrict the CA template to the authorized machine or enrollment account, certificate purpose and permitted subject names.
2. Publish the exact bytes of [Invoke-CertificateLifecycle.ps1](Invoke-CertificateLifecycle.ps1) at an immutable HTTPS URI accessible to Azure Automation. The launcher has no secrets. Set `launcherUri` and `launcherSha256` to that URI and the base64 SHA-256 digest. Choose a future UTC `scheduleStartUtc` and set `activate` to false on the first deployment.

   ```powershell
   $file = (Resolve-Path './Invoke-CertificateLifecycle.ps1').Path
   [Convert]::ToBase64String([Security.Cryptography.SHA256]::HashData([IO.File]::ReadAllBytes($file)))
   ```

3. Set `certificateLifecycle` in Bicep or `certificate_lifecycle` in Terraform to the profile object. Either variant provisions the vault private endpoint, Automation account, hybrid group, pinned launcher and a disabled hourly schedule. Automation assets hold the deployed Python reconciliation code and approved certificate settings. The account's system identity receives Key Vault Certificates Officer on the vault. Use a dedicated vault and restrict Automation asset and runbook editing to the workload's administrators.
4. Register an extension-based Windows Hybrid Runbook Worker in `certificate-workers`. Its machine must resolve and reach the vault privately, reach the approved enterprise CA and authenticate to it under the hybrid worker service identity. Install Windows `certreq.exe`, the Az.Accounts PowerShell module, Python 3.10+ on the worker service's PATH, the pinned CA root PEM and the packages in [requirements.txt](requirements.txt). The worker uses the Automation system identity to access Azure and Windows credentials to enroll at AD CS. [Hybrid worker identity and runtime](https://learn.microsoft.com/azure/automation/automation-hrw-run-runbooks)
5. Run `renew-certificate` manually **on certificate-workers**. Verify the CA template's approval policy, validity, DNS, trust chain and key usage. The first issuance creates an exportable RSA TLS key and PKCS#12 secret for consumers that install a certificate. Renewals preserve the vault's existing certificate policy. A current or disabled certificate, a different issuer policy, an unexpected SAN, a short-lived certificate or a chain outside the approved trust root cannot trigger replacement with an unverified leaf.
6. For a near-expiry trigger, run [New-ExpiryWebhook.ps1](New-ExpiryWebhook.ps1) in an authorized Az PowerShell session. Capture its output into a SecureString variable. Supply that one-time URL through your deployment secret store as `certificateExpiryWebhookUrl` (Bicep) or `certificate_expiry_webhook_url` (Terraform). Set `activate` to true and apply. Event Grid filters events for this vault and certificate. The webhook runs in the same hybrid group. Rotate the webhook before its expiry and protect Terraform state containing deployment parameters. The hourly job independently covers missed events, first issuance and retry. [Key Vault events](https://learn.microsoft.com/azure/event-grid/event-schema-key-vault) · [Automation webhooks](https://learn.microsoft.com/azure/automation/automation-webhooks)

## Certificate handoff and recovery

Grant the consuming service access to the individual TLS secret and configure the versionless `consumerSecretUri` returned by the worker. Confirm its polling or reload interval and check the serial number it actually serves. The runbook returns identifiers and leaves the private key in Key Vault. Only consumers granted secret access receive the exportable PKCS#12 material.

An unavailable CA or invalid response leaves the current version active. The next run reads the pending CSR and reuses it. The worker compares the returned leaf's public key to the CSR, validates the exact SAN and TLS server certificate chain, and accepts only a certificate that extends beyond the renewal window. Inspect AD CS request disposition and the pending Key Vault operation after repeated failures. The supplied CA adapter is for auto-issuing templates. A pending manual CA approval requires an operator to retrieve and merge the approved chain. A crash after CA issuance and before Key Vault merge can issue a second leaf for the same CSR.

## Verify locally

Run `terraform test` in both Terraform variants. From the starter, run the following application and Bicep checks.

```sh
python -m pip install -r certificate-lifecycle/requirements.txt
python certificate-lifecycle/tests/test_renewal.py -v
pwsh -File certificate-lifecycle/tests/test_dispatch.ps1
python certificate-lifecycle/tests/validate.py --bicep PATH_TO_BICEP
```

The local CA signs real CSRs. A loopback HTTP service implements the pending Key Vault create/read/merge requests, and the CA command fixture writes the same DER certificate and PKCS#7 chain that the Windows adapter reads. The test serves both certificate versions over TLS, injects an unavailable CA and a wrong-key response, and checks that the prior certificate serves until the verified renewal succeeds. Live AD CS template enrollment, Azure identity and private DNS, Event Grid delivery and the consuming service's reload require tenant verification.
