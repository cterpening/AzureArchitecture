# Pilot Exchange access from Outlook desktop, mobile and the web

Use these four Conditional Access policies with a small Exchange Online test group. They cover the Exchange Online path in Microsoft's hybrid messaging designs. The tenant can use its existing synchronized or federated identities. The on-premises mailbox, AD FS and Web Application Proxy variants require their own pilot. [Desktop architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/secure-hybrid-messaging-client) · [Mobile architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/secure-hybrid-messaging-mobile) · [Browser architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/secure-hybrid-messaging-web)

| Policy | Pilot traffic | Enforced requirement |
| --- | --- | --- |
| Modern Outlook MFA | Modern mobile and desktop clients | MFA |
| Managed mobile Outlook | Modern clients on iOS and Android | MFA and a compliant device |
| Outlook web MFA | Browser access to Exchange Online | MFA |
| Block legacy mail | Exchange ActiveSync and other legacy client categories | Block |

Every rule targets Exchange Online, includes one pilot security group and excludes a distinct emergency access group. Review group membership and keep a tested emergency access path. Use supported Outlook clients, a licensed Exchange test mailbox, a second mailbox to receive the pilot messages, registered MFA methods, Entra Conditional Access licensing, and Intune enrollment and compliance for the mobile case. Confirm the tenant's Exchange authentication policy and legacy protocol settings. [Conditional Access client conditions](https://learn.microsoft.com/en-us/entra/identity/conditional-access/concept-conditional-access-conditions) · [Grant controls](https://learn.microsoft.com/en-us/entra/identity/conditional-access/concept-conditional-access-grant)

## Deploy the report-only policies

Choose a single writer and deployment method per tenant. Terraform manages the policy IDs in its state. For the Bicep path, the ARM deployment renders the four policy bodies. The accompanying Graph command publishes those bodies in the directory. Only the Graph command changes Conditional Access. Use a tenant-approved operator with Conditional Access Administrator and appropriate delegated Microsoft Graph permissions.

```powershell
terraform -chdir=terraform init
terraform -chdir=terraform plan -out=pilot.tfplan "-var=pilot_group_id=$pilotGroup" "-var=emergency_group_id=$emergencyGroup"
terraform -chdir=terraform apply pilot.tfplan
terraform -chdir=terraform output -json policy_ids
```

```powershell
az deployment group create -g $resourceGroup -f main.bicep -p pilotGroupId=$pilotGroup emergencyGroupId=$emergencyGroup --query properties.outputs.policies.value -o json | Set-Content policies.json
Connect-MgGraph -TenantId $tenant -Scopes Policy.Read.All,Policy.ReadWrite.ConditionalAccess
.\Set-ExchangePilot.ps1 -TenantId $tenant -PolicyFile policies.json -WhatIf
.\Set-ExchangePilot.ps1 -TenantId $tenant -PolicyFile policies.json
```

Run Entra What If for the pilot and emergency users, Exchange Online, the expected client category and device platform. Check the actual report-only decisions in sign-in logs, including a compliant and a noncompliant device. Save the policy IDs and the settings approved by your identity owner. When the pilot is ready for enforcement, use the same flow with Terraform `enforce=true` or Bicep `enforce=true`. Returning the input to false puts the owned pilot rules back into report-only mode. Conditional Access changes and sign-in log publication can take time. [Graph What If evaluation](https://learn.microsoft.com/en-us/graph/api/conditionalaccessroot-evaluate?view=graph-rest-1.0)

## Verify each client

Start a fresh test run for each client. Record the UTC start time, a new GUID, the pilot UPN and the independently confirmed application ID for the chosen client. Keep the MFA and negative tests within the pilot scope. Use the corresponding policy ID for the positive and negative sign-ins. With fresh sign-in required, use the following procedures.

| Client | Positive exercise | Negative exercise |
| --- | --- | --- |
| Desktop | Open a supported Outlook desktop profile, complete MFA, receive a fresh pilot message and send a message from that profile to the witness mailbox. | Decline the pilot's fresh MFA challenge. Verify that the failed sign-in cannot retrieve a newly sent marker. |
| Mobile | On an enrolled compliant iOS or Android device, add the mailbox using its email address. Observe automatic discovery, complete MFA and synchronize a newly received message. Send the witness message from Outlook mobile. | Repeat sign-in on a designated noncompliant pilot device and confirm the managed-mobile rule denies mailbox access. |
| Web | Use a fresh browser session at Outlook on the web. Complete MFA, open a fresh pilot message in OWA and send the witness message from the web session. | In a second fresh browser session, decline the required MFA and confirm the mailbox page and its new marker are inaccessible. |

Use the exact subject `Exchange pilot <desktop|mobile|web> <run-guid>` for each witness message. Capture the allowed and denied sign-in event IDs, the positive policy and authentication details, and the witness mailbox's Graph message ID. Record client version, discovery or mailbox URL, and the observed retrieval or denial in the pilot notes. Browser access to Exchange admin center and on-premises Exchange protocols have separate endpoints and authorization requirements.

Run [Get-PilotEvidence.ps1](Get-PilotEvidence.ps1) in an authorized read-only Graph session with access to the sign-ins, applied Conditional Access decisions and both pilot identities. For an independent witness mailbox, use approved delegated shared-mailbox read access or a mailbox-scoped application identity. The command validates event time, tenant, user, client application and category, policy outcome, MFA details and delivery to the witness. The sign-in read uses the Graph beta schema for authentication steps and resource tenant. The mailbox and policy operations use Graph v1.0. The pilot requires interactive, fresh MFA and checks the registered mobile device's compliance on both outcomes. For mobile, a generic Conditional Access denial also needs a successful MFA step so that an MFA failure cannot count as device-denial evidence. It returns event and message IDs for correlation with the pilot observations. [Graph beta sign-in fields](https://learn.microsoft.com/en-us/graph/api/resources/signin?view=graph-rest-beta) · [Entra sign-in error codes](https://learn.microsoft.com/en-us/entra/identity-platform/reference-error-codes) · [Graph messages](https://learn.microsoft.com/en-us/graph/api/message-get?view=graph-rest-1.0)

```powershell
.\Get-PilotEvidence.ps1 -TenantId $tenant -Client mobile -UserId $pilotUser -WitnessUserId $witness -ClientAppId $outlookMobile -PolicyId $mobilePolicy -AllowedSignInId $approved -DeniedSignInId $denied -RunId $run -MessageId $message -Start $start
```

## Local checks

Run `terraform -chdir=terraform test` after backend-disabled initialization and `python tests/test_policy.py --bicep bicep` with PowerShell 7 available. These checks exercise provider plans, both Bicep rollout modes, deployment against a Graph fixture, and the sign-in and mailbox evidence verifier. Outlook sign-in, device discovery, MFA enforcement and mailbox delivery require the tenant pilot.

The policies live in the Entra directory. Azure resource tags, Azure resource managed identities and per-resource Azure Monitor diagnostic settings do not apply to these policy objects. Entra sign-in and audit logs provide their audit trail.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
