# Ten-case Azure composition batch

Target: `C:\src-IBM\AzureArchitecture`. Accelerator: `C:\src-IBM\AgenticDevelopment`.

This target-owned batch reuses the frozen first pilot renderer in `../composed-azure/compose.py`, the accelerator HCL reader, and the user-supplied Azure icon library. It adds reviewed recipes for ten Terraform examples. It does not change the IaC or claim general adapter coverage.

Each output has overview and engineering SVGs, two editable Draw.io sheets, HTML with a searchable configuration explorer, a complete declaration ledger, canonical graph, source fingerprints, icon hashes, evidence, and selected/omitted resource coverage per view. Duplicate or invalid declarations stay in the ledger; they are not silently resolved. Resource families and conditions remain symbolic. No provider, Terraform/OpenTofu process, state, Azure session or cloud inventory is used.

## Rebuild and replay

Run from the accelerator root. Example read-only byte-for-byte replay:

```powershell
.\.venv\Scripts\python.exe C:\src-IBM\AzureArchitecture\ADLC_Docs\diagrams\architecture\authoring\complex-ten-2026-10-25\run.py --target-root C:/src-IBM/AzureArchitecture --toolkit-root C:/src-IBM/AgenticDevelopment --case gaming-platform --replay ADLC_Docs/diagrams/architecture/gaming-platform/v1
```

To create a reviewed new version, replace `--replay ...` with `--icon-root C:/src/Azure_Public_Service_Icons --out ADLC_Docs/diagrams/architecture/gaming-platform/v2`. Existing version directories must not be overwritten. Changed source, runtime, authoring or icons require review and a new baseline/version. Never update the pinned baseline merely to silence a failure.

All Python and JSON authoring files are fingerprinted in each package. Freeze this directory after publication. Future authoring changes should start a new sibling batch, leaving both this directory and the original `composed-azure` intact.

`validate.py` exposes `validate(root, toolkit, icons, case)` for independent declaration counts, source proofs, graph coverage, placement, Draw.io editability, icon completeness, geometry, deterministic builds and negative mutations. `gallery.py` builds a gallery of explicitly selected published packages using repeated `--package` arguments.

## Icon decisions

The previous approved Firewall Policy, AKS node-pool and Private DNS icon mappings are retained. Dedicated ML compute and Spark symbols were not available and proposed aliases were not approved at publication. Compute and Spark resources are grouped into their actual workspace symbols, with configuration notes and all source records retained. No substitute icons were invented. Standalone symbols can be added in a future version after the user resolves those icon choices.

## Evaluation

See `../../../../architecture/complex-ten-evaluation/2026-10-25/README.md` and the gallery at `../../complex-ten-portfolio/v1/index.html`. This is a curated source-diagram evaluation, not a deployment or live-cloud validation.
