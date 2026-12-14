# Teamcenter baseline spoke and product revision acceptance

This companion implements the application traffic path for a dedicated Teamcenter deployment. A new spoke has private web, enterprise and database subnets. Each subnet has its own network security group. Its named application listener accepts the preceding tier and denies other callers. The three NSGs stream resource logs to the supplied workspace. A dedicated operations managed identity receives Reader on the spoke. [Microsoft baseline architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/manufacturing/teamcenter-baseline)

| Destination | Permitted caller | Protected listener |
| --- | --- | --- |
| Active Workspace gateway / web tier | Application Gateway subnet | TCP 443 |
| Teamcenter enterprise tier | Web tier | Site-configured enterprise TCP port |
| SQL Server resource tier | Enterprise tier | TCP 1433 |

Deploy [main.tf](main.tf) using Terraform in this directory, or [main.bicep](main.bicep) at resource-group scope. Supply an unused spoke range, three non-overlapping subnet ranges of /24 or smaller within that spoke, the real Application Gateway subnet, the enterprise port from your installed Teamcenter deployment, and the workspace ID. Use the deployment outputs to place the corresponding VMs. Review the Terraform plan or Bicep what-if before applying. The rules protect only these three destination listeners. NSG defaults and other flows must be reviewed in the site design, including SQL availability groups, FMS, search, license servers, administration and identity traffic.

Install and integrate a supported Teamcenter stack. This pilot selects Teamcenter 2606 and Microsoft SQL Server 2022 on Windows VMs, subject to the site's licensed Siemens certification matrix for the exact Teamcenter update, Active Workspace, SQL release/CU and OS. Save the vendor compatibility evidence before installation. Microsoft describes SQL Server on Azure VMs for this baseline. Provision the licensed database, HA and backup policies, web and enterprise VMs, SAML identity integration, Teamcenter Security Services, server manager, file store/FMS, search, licensing and application gateway with a trusted TLS certificate. Configure hub peering, firewall routing, private DNS and egress. The site owns these systems. [Siemens release history](https://blogs.sw.siemens.com/teamcenter/new-in-teamcenter/) · [Siemens Support Center](https://support.sw.siemens.com/)

## Live product revision

1. In an isolated pilot project, sign in to Active Workspace at the published HTTPS name with a permitted test identity. Capture a redacted successful identity-provider sign-in, the application request/time, and the owning web/enterprise instance. Ask the database operator to corroborate the resource-tier instance and application connection in that time window. Keep tokens, credentials, cookies and production product data out of the evidence.
2. Select a dedicated test item with a known revision, for example `QA-111/A`. Export the selected product and revision in PLM XML with a site-approved transfer mode that preserves the Product's `productId`, ProductRevision's `revision` and local `masterRef`, and each object's Teamcenter `ApplicationRef`. Save the original export unchanged.
3. Use the supported **Revise** operation in Active Workspace. Assign the next test revision, save, reopen it through the web tier and export the saved revision. Have a second permitted user in an independent session locate the exact item and new revision, then make their own server export. Preserve independent export metadata. Retain the product audit entry showing the editor and operation. A separate denied account should fail to edit this pilot project.
4. Compare all three unmodified exports. The verifier resolves document-local IDs, insists that revisions link to the same product, checks the new revision object is distinct, and matches the new object's Teamcenter application reference across the two saved exports. It rejects byte-identical copies as independent evidence. If the transfer mode produces identical bytes, use an export mode that records the independent capture or review the two product audit receipts separately. [Siemens PLM XML](https://www.siemens.com/en-us/products/plm-components/plm-xml/) · [ProductRevision schema](https://media.plm.automation.siemens.com/open/plm-xml/docs/v7.0.3/documentation/plmxml_ProductRevision.html)

```bash
python revision.py --before before.xml --saved revised.xml --independent reopened.xml \
  --item QA-111 --old-revision A --new-revision B --receipt revision-receipt.json
```

For named-reference attachment bytes or FSC recovery, use the separate [Teamcenter file server cache check](../README.md). Preserve those receipts alongside the application sign-in, revision and network evidence where the deployed storage topology applies.

## Offline verification

Run `terraform init -backend=false` and `terraform test`, `python tests/test_infrastructure.py --bicep <bicep-cli>` and `python -m unittest discover -s tests -p test_revision.py -v`. The snapshot checks subnet associations and evaluates permitted and denied source addresses against the deployed rules. The revision fixtures exercise the Siemens document structure, mismatched master, wrong object, duplicated capture and persisted revision reference. Product certification, actual SSO, installed tier connectivity and committing a licensed Teamcenter revision require the live environment.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
