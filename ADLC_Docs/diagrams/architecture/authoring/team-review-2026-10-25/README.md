# Team source documentation authoring

This target-owned pilot rebuilds the 15 reviewed AzureArchitecture Terraform cases as
engineering documents: configured topology maps, rule/route/pool/entity comparison
sheets, and paginated configuration sheets. The HTML workbench has sheet and resource
search, chapter selection, readable-size viewing, and links to SVG and editable Draw.io.
Open an SVG directly to follow links inside it; the workbench uses an image preview.

Roots: accelerator `C:\src-IBM\AgenticDevelopment`; target
`C:\src-IBM\AzureArchitecture`; verified icons `C:\src\Azure_Public_Service_Icons`.
`cases.json` identifies the exact source directories, original Microsoft references,
known source limitations and new output versions. `source-baseline.json` pins source
bytes. Prior authoring and published versions are dependencies and remain unchanged.

Use the accelerator's existing Python environment with its pinned HCL parser:

```powershell
& 'C:\src-IBM\AgenticDevelopment\.venv\Scripts\python.exe' `
  'C:\src-IBM\AzureArchitecture\ADLC_Docs\diagrams\architecture\authoring\team-review-2026-10-25\build.py' `
  --case gaming-platform --replay
```

`--replay` is read-only and uses packaged icon bytes. It compares the entire regenerated
bundle with the saved version. Without a switch, the command only reports build totals.
`--publish` prints each destination and creates a new version; it refuses an existing
output. For future edits, create another authoring snapshot and new output versions.
Do not edit this snapshot after publication: source manifests fingerprint its Python
and JSON files and the shared original recipes/runtime.

Evidence rules:

- Read declared Terraform only; no evaluation, provider validation, Terraform state,
  live Azure collection, Kubernetes inspection or database/storage content reads.
- Values carry their resource, nested-block path and source line. Unnamed blocks use
  `@L<line>`; named blocks use their declared names. Dynamic blocks remain templates.
- Input defaults are separately labeled. An expression's default is not a resolved
  deployment value. Resources using count/for_each remain declaration families.
- Connector evidence is checked against the exact resource reference in the source.
  References do not prove runtime traffic, reachability or effective permissions.
- Every declaration is accounted for. Conflicting declarations have no chosen winner.
  Safe projected settings appear on configuration sheets; omitted fields have a ledger.
  Secrets, raw app-setting bodies and literal account identifiers are excluded.
- Technical summaries support singular/plural NSG address and port forms. Full
  configuration sheets retain the original field names and source locations.
- Configuration grouping is for document navigation and does not assert containment.
- Service symbols use verified mappings. The Synapse icon is explicitly approved for
  a labeled Spark pool. ML compute cluster/instance declarations remain configuration
  tables because icon substitution was not approved.

`verify.py` checks source counts, setting/resource coverage, exact connector evidence,
source lines, graph contracts, native Draw.io structure, stale-source rejection and
determinism. Browser evidence and visual-review records live in
`ADLC_Docs/architecture/team-review/2026-10-25/`. Structural validation is distinct from
visual acceptance; native Draw.io editor behavior and PDF export have not been tested.

This pilot does not expand portable skill/runtime support or establish Bicep, ARM,
OpenTofu executable, module expansion, arbitrary-source layout or cloud parity support.
