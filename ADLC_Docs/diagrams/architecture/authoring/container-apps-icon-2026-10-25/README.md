# Container App icon revision

This frozen authoring snapshot produces Container Apps v2 from the same pinned
Terraform sources as v1. The user approved the Worker Container App asset with the
explicit **Container App family** label; see `icon-approval.json` and `icons.json`.
The family has its own card in the networking and identity views. Environment and
managed-identity connectors are checked against exact source fields. Configuration
sheets retain all 107 projected settings and the duplicate-workspace diagnostic.

Accelerator: `C:\src-IBM\AgenticDevelopment`; target:
`C:\src-IBM\AzureArchitecture`; icons: `C:\src\Azure_Public_Service_Icons`.
All output and evaluation files are target-owned beneath `ADLC_Docs/`.

Replay the new package and check preservation of the previous ten:

```powershell
& 'C:\src-IBM\AgenticDevelopment\.venv\Scripts\python.exe' `
  'C:\src-IBM\AzureArchitecture\ADLC_Docs\architecture\container-apps-icon\2026-10-25\saved-package-check.py'
```

The evaluation wrapper calls package builders directly; the inherited `build.py
--replay` CLI reaches its new-output guard first and rejects existing folders.
No published Python/JSON snapshot or diagram bundle should be edited in place.
Use a new authoring snapshot and new output version for subsequent changes.

Scope remains declared Terraform. Resource families are not expanded into deployed
instances. References and role assignments do not prove running traffic or effective
access. Secrets and unprojected fields remain excluded with an omission ledger.
No source IaC, cloud configuration, provider validation or data-plane reads are part
of this presentation revision. Native Draw.io editor behavior and PDF export are
untested; SVG rendering, native export structure and browser navigation are checked.
