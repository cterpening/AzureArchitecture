# Reconcile Defender XDR and Sentinel incidents

This companion connects an existing Sentinel workspace to the approved incident and alert sources and installs the Kusto function `XdrCaseMembership(CaseNumber:string)`. Its read-only collector compares the original Defender XDR incident with the Sentinel case. The receipt records the provider incident ID, the workspace case GUID, each matched alert ID, product and activity window. [Integration architecture](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/microsoft-365-defender-security-integrate-azure) · [Defender XDR second-layer architecture](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/microsoft-defender-xdr-build-second-layer-defense)

## Workspace setup

Use [Terraform](terraform/main.tf) or [Bicep](bicep/main.bicep) and supply the existing workspace and SOC group. With the default Defender portal mode the portal manages the XDR connector. The templates install the saved query and grant the SOC group Log Analytics Reader on the workspace. An Azure portal workspace can explicitly enable the manual XDR incident connector. A separate option enables Defender for Cloud alerts for one nominated subscription. Inspect existing connectors, claim the existing resources in the selected tool if necessary, and check incident-creation rules for duplicate ingestion before enabling manual connectors. Defender portal onboarding enables the XDR connector automatically. [Connector prerequisites and portal behavior](https://learn.microsoft.com/en-us/azure/sentinel/connect-microsoft-365-defender) · [Defender for Cloud integration](https://learn.microsoft.com/en-us/azure/sentinel/connect-defender-for-cloud)

| Signal source | What must exist for a real comparison |
| --- | --- |
| Defender for Endpoint, Office 365, Identity or Cloud Apps | The applicable licensed workload is onboarded, and its permitted alerts appear as members of the selected XDR incident. |
| Defender for Cloud | The approved subscription reports alerts, and the workspace receives them through the intended connector. |
| Defender XDR incident | A permitted analyst can read the incident and its expanded alerts. Consent to the delegated Graph scope `SecurityIncident.Read.All` in a single-tenant public-client app registered for the pilot. |
| Sentinel workspace | The same analyst has workspace query access and consent to delegated Log Analytics `Data.Read`. Use the Log Analytics workspace GUID when collecting and its ARM resource ID in Terraform. |

## Run the comparison

Install `azure-identity` into a Python virtual environment for live collection. Select a known, benign case. Sign in as an assigned analyst when prompted.

```bash
python collect.py --tenant "$TENANT" --workspace "$WORKSPACE_GUID" --client "$PUBLIC_CLIENT_ID" --incident "$CASE_NUMBER" --product microsoftDefenderForEndpoint --product microsoftDefenderForOffice365
```

The collector pages through expanded alerts, queries `SecurityIncident` and `SecurityAlert`, and matches exact identifiers. It requires the same members, products and activity windows within two minutes. It rejects duplicate cases, partial query results and missing signals. Logs ingestion can lag the source case. Preserve the mismatch and rerun after ingestion. To verify second-layer analyst access, repeat the permitted read with an unassigned pilot identity and record the service's authorization denial. Use the same tenant, workspace and case number for both attempts. [Graph incident API](https://learn.microsoft.com/en-us/graph/api/security-list-incidents) · [Sentinel incident fields](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/securityincident)

Run `python tests/test_incidents.py`, `python tests/check_deployment.py --bicep bicep` and the native Terraform tests locally. The synthetic case includes three product signals. It exercises paging, identity scopes, identifier mapping, discrepancies and denied reads. A licensed cross-product detection and real analyst authorization still need confirmation in a tenant.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
