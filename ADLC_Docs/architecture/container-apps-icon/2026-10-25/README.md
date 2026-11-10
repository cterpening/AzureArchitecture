# Container Apps icon revision

[Open Container Apps v2](../../../diagrams/architecture/container-apps-platform/v2/index.html) |
[Updated ten-case gallery](../../../diagrams/architecture/team-next-ten-portfolio/v2/index.html) |
[Previous Container Apps v1](../../../diagrams/architecture/container-apps-platform/v1/index.html)

The user approved **Worker Container App** with the explicit label **Container App
family**. Both topology views now show the family as a separate service card using
that verified local SVG. The networking view includes its environment binding; the
identity view includes its user-managed identity binding and existing role grants.
The configuration header also carries the explicit family label with its icon.

The source facts remain unchanged: 22 declarations, 20 catalog resources, 107 safe
projected settings, 11 sheets including two topology maps. The duplicate Log Analytics
workspace finding remains visible. The app's `for_each` is still a declaration family,
not a claim about deployed instances or running traffic. No source IaC was changed.

The new gallery changes only the Container Apps entry to v2. All other entries retain
their previous bundles; the previous gallery and Container Apps document remain intact.

Verification records:

- [Source, evidence, layout and native export checks](validation.json).
- [Approved asset, exact labels and unchanged source facts](icon-check.json).
- [Rendered SVG bounds and review images](preview-review.json).
- [Browser navigation, all 11 sheets and gallery checks](browser-final.json).
- [Byte-identical regeneration and previous-ten preservation](replay.json).
- [Local links and source anchors](link-check.json).
- [Publication](publication.json) and [saved approval](../../../diagrams/architecture/authoring/container-apps-icon-2026-10-25/icon-approval.json).

Both revised maps were visually inspected. Provider/cloud validation, native Draw.io
editor behavior and PDF export were not run. Read-only replay uses the evaluation
wrapper documented in the [authoring README](../../../diagrams/architecture/authoring/container-apps-icon-2026-10-25/README.md).
