# Sentinel incident response for an isolated pilot application

An incident titled `Approved pilot access drill` starts a Consumption Logic App in a Sentinel workspace. The playbook uses its managed identity to start a PowerShell 7.4 Automation job. A separate analyst must approve an incident-specific block for the configured pilot account. The protected application checks the block after it authenticates the user. The account retains access to other applications. [Architecture Center scenario](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/microsoft-sentinel-automated-response) · [Microsoft Sentinel incident trigger](https://learn.microsoft.com/en-us/azure/sentinel/automation/playbook-triggers-actions)

## Deploy and authorize

Choose [Terraform](terraform/main.tf) or [Bicep](bicep/main.bicep). Use a dedicated resource group with an onboarded Sentinel workspace, a system-assigned Automation account and an existing Storage account reachable over HTTPS by the Automation worker, reviewers and pilot application. The parent starter provisions the first two services. Use an account designated for the three private containers named `approvals`, `blocks` and `receipts`. Use a region that supports the Automation runtime and the Sentinel managed connector.

Supply the object IDs for one pilot user, the approver group, the authenticated pilot application's managed identity and the tenant's Microsoft Sentinel automation service principal. The deployment gives the automation service its playbook role at the dedicated resource group. The Logic App receives Sentinel Reader at the workspace, Job Operator at the Automation account and Runbook Operator at the published runbook. The Automation identity can read approval blobs and write block markers and receipts. The approver group writes only approvals. The application identity reads blocks. The release manifest identifies the exact script bytes Azure Automation imports. [Managed connector identity](https://learn.microsoft.com/en-us/azure/sentinel/automation/authenticate-playbooks-to-sentinel) · [Runbook release](release.json)

The automation rule starts disabled. Install [the application access check](pilot_access.py) after normal Entra authentication and before serving the pilot route. Pass the verified `oid` claim and a Blob container client using the application managed identity. Deny the request on a block and return a service error if Storage cannot be checked. In the pilot app, verify both the pilot user and a separate control user can access the route. Then enable `enableRule` or `enable_rule` and create the synthetic incident with the exact title.

## Approval and recovery

The first run records `AwaitingApproval`. From the case in the assigned workspace, an approver verifies that the incident and configured pilot subject are the intended pair. Upload a JSON document to `approvals/<incident-guid>.json` under the approver's own Entra identity. Supply the full incident ARM ID, the pilot user object ID, a decision of `Approve` or `Deny`, and a future ISO 8601 expiry with a UTC offset.

```json
{
  "incidentId": "/subscriptions/<subscription>/resourceGroups/<group>/providers/Microsoft.OperationalInsights/workspaces/<workspace>/providers/Microsoft.SecurityInsights/incidents/<incident-guid>",
  "subjectId": "<pilot-user-object-id>",
  "decision": "Approve",
  "expiresAt": "<future-UTC-timestamp>"
}
```

Rerun the playbook from the same incident after recording approval. Check WorkflowRuntime in the Sentinel workspace, the Automation job and the blobs under `receipts/<incident-guid>/`. The first valid decision is locked. A denied decision stays denied. A failed block write records `ActionDenied` when receipt storage remains writable. A subsequent job can retry while the approval is valid. A successful job creates one `blocks/<subject-id>/<incident-guid>.json` marker and records `Applied`. Each case owns its own marker. An authorized operator can remove that case's marker after recovery. Rerunning a completed case preserves that release.

## Verification

Install [the test dependency](tests/requirements.txt) in a Python virtual environment. Run `python tests/exercise.py` with PowerShell 7 and Docker available. It invokes the shipped PowerShell decision routine against a loopback-only Azurite instance with independently scoped container SAS credentials. A real HTTP application checks the storage markers. The drill covers an unrelated user, missing and denied approvals, a changed decision, storage denial, a lost success acknowledgement, repeated jobs and operator release.

Run `python tests/check_deployment.py --bicep bicep` and the native Terraform tests. The Bicep and Terraform checks verify trigger scope, workflow and runbook linkage, the release hash, the approval boundary and the opt-in rule. The Linux fixture uses synthetic callers. Tenant acceptance still requires a Sentinel-generated callback, actual managed identities, an authorized analyst, Automation job creation and sign-in to the protected pilot workload.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
