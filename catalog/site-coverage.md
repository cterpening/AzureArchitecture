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
