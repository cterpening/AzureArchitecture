# Website coverage mappings

The private architecture catalog is the inventory; `site-mappings.json` selects
the reviewed Microsoft source-to-starter relationships shown on the companion
website. The public slug is stable; do not recycle it when a source link moves.
An article can reference more than one catalog ID if all variants use the same
canonical Microsoft Learn URL.

## Generate the public asset

Run in the repository root with PowerShell 7:

```powershell
pwsh -NoProfile -File scripts/export-site-coverage.ps1 -OutputPath /path/to/coverage.js
```

Review and publish only the generated `coverage.js` to the public website repo.
The export includes only the public ID, Microsoft source URL, available formats,
and status. Private folder paths, notes, history, and code are not published.
Missing entry files, duplicates, or noncanonical URLs stop export. A mapped
starter has checked-in IaC; it is not deployed, fidelity-checked, or public.
Publishing downloadable code is a separate approval and validation step.

## Reconcile the website and the repository

Use the [official Microsoft Browse inventory](https://learn.microsoft.com/en-us/azure/architecture/browse/)
for article discovery, and the private catalog for actual implementation and
verification. The generated public mapping is a reviewed subset, not a count of
finished starters. Match on the canonical Microsoft URL after checking redirects.
Several distinct starter variants can match one article; don't turn them into
duplicate public rows. Treat missing or inaccessible sources as unresolved, not
as removed.

A starter has two separate verification records (Terraform and Bicep). Record
the test path, what passed, and the evidence commit. `offline_passed` means
offline checks passed at that revision, not that a cloud deployment succeeded.
Hub-spoke is the reference. Its overall implementation status is separate
from those checks. Do not infer parity from two files existing.

### Initial reconciliation: refreshed starters

| Starter | What to reconcile before claiming public coverage |
| --- | --- |
| Hub-spoke | The source and both formats are already mapped. The public card must still say the project code is not public. |
| Basic App Service | The older source redirects to the [current basic web app article](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/basic-web-app). Reconcile the catalog and public inventory against that canonical URL before mapping. |
| Private Endpoint Hub | [Microsoft's Private Link guide](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network) resolves but isn't in the current public listing by that URL. Check whether to index the guide separately; compare DNS and resolver scope before mapping. |
| App Service Landing Zone | The [zone-redundant baseline](https://learn.microsoft.com/en-us/azure/architecture/web-apps/app-service/architectures/baseline-zone-redundant) is indexed. Both private starters passed offline Node.js 24 checks. Any future mapping should describe the outbound VNet integration and disclose the missing WAF gateway, private ingress and zone redundancy. |
| Multi-Region Web App | The private catalog now links to [Microsoft's multi-region App Service guidance](https://learn.microsoft.com/en-us/azure/architecture/web-apps/guides/multi-region-app-service/multi-region-app-service). Any future public mapping should identify the Traffic Manager DNS variant and disclose that Front Door and SQL data failover are outside this starter. |
| Static Web Apps | The old site-plus-API link could not be verified. Keep this as a host-only starter and don't advertise an integrated API. |

When adding coverage, verify both entry points, run each format's offline tests
for the default and one meaningful variation, and record intentional omissions.
Publish only the reviewed mapping (not private code, paths, or verification
details). For the broader compare, use the [catalog reconciliation backlog](../BACKLOG.md#later-reconcile-the-full-architecture-center-catalog).
