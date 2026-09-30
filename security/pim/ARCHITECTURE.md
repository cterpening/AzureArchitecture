# Architecture Notes — Privileged Identity Management (PIM)

## Why PIM?

Standing privileged access (permanent role assignments) violates least-privilege:
- An attacker who compromises a Global Admin account gains persistent elevated access
- A disgruntled employee retains elevated access until manually revoked
- No audit trail of *why* someone elevated their privileges

PIM solves this with **just-in-time (JIT) activation**: eligible users get no standing privileges. They must explicitly activate a role, provide a reason, and (optionally) be approved by another admin. The role expires automatically.

## JIT Activation Flow

```
1. User requests role activation in Entra ID PIM portal
2. PIM checks: eligible assignment + approval policy + time limit
3. (If required) Approver receives notification and approves/denies
4. User completes MFA (mandatory for privileged roles)
5. Role is activated for the requested duration (max configurable per role)
6. Activation + all subsequent actions logged to Entra Audit Logs
7. Role automatically expires — no manual de-provisioning needed
```

## PIM Role Configuration Recommendations

| Role | Activation Duration | Approval Required | MFA |
|------|-------------------|------------------|-----|
| Global Administrator | 1 hour | Yes (2 approvers) | Yes |
| Privileged Role Administrator | 4 hours | Yes (1 approver) | Yes |
| Subscription Owner | 8 hours | Yes (1 approver) | Yes |
| Contributor | 8 hours | No | Yes |
| Reader | 24 hours | No | No |

## Break-Glass Account Strategy

The `uid-pim-breakglass-dev` User-Assigned Identity is for emergency automation:
- Stored in Key Vault with no public access
- Not a member of PIM eligible groups (to ensure it bypasses PIM during emergencies)
- Credentials rotated quarterly via Key Vault access policy + custom rotation automation
- Usage triggers an Azure Monitor alert (any Key Vault secret access)

## Compliance Considerations

| Framework | Requirement | Implementation |
|-----------|------------|---------------|
| CIS Azure Benchmark | Ensure that 'Owner' role assignments are limited | PIM eligible-only assignments |
| NIST 800-53 AC-6 | Least Privilege | JIT activation, time-bounded |
| ISO 27001 A.9.2 | User access provisioning | Approval workflow + audit |
| SOC 2 CC6.3 | Logical access restricted | PIM + access reviews |

## Supporting Infrastructure Decisions

### 365-Day Log Retention
Compliance frameworks typically require 1 year of privileged access audit logs. The Log Analytics workspace retention is set to 365 days. For longer retention, connect to Azure Storage (this pattern deploys GRS storage for archival).

### GRS Storage for Audit Archive
Geo-Redundant Storage ensures audit logs survive a regional failure — critical for compliance evidence collection.

### Key Vault Purge Protection
Purge protection prevents audit evidence stored in Key Vault from being permanently deleted, even by admins — supporting non-repudiation requirements.

## Known Gaps (sandbox vs production)

1. No PIM role assignment policies deployed — configure `azurerm_role_management_policy` for each role (requires `azurerm` 3.51+)
2. No access review schedules — configure quarterly reviews via Microsoft Graph API or Entra ID portal
3. No Entra Diagnostic Settings → Log Analytics — requires subscription-level diagnostic setting for Entra ID audit/signin logs
4. No Microsoft Sentinel connection — production should connect Log Analytics to Sentinel for PIM alert rules
5. No break-glass account group — create an emergency-access group excluded from Conditional Access policies

## References

- [PIM documentation](https://learn.microsoft.com/en-us/azure/active-directory/privileged-identity-management/pim-configure)
- [PIM Azure resource roles](https://learn.microsoft.com/en-us/azure/active-directory/privileged-identity-management/pim-resource-roles-overview)
- [Break-glass accounts](https://learn.microsoft.com/en-us/azure/active-directory/roles/security-emergency-access)
- [CAF Identity baseline](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/govern/identity-baseline/)
