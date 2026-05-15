# /scaffold-bicep

Scaffold a Bicep template or module for an Azure resource.

## Prompt template

Create a Bicep scaffold for `$ARGUMENTS`.

Requirements:

- Prefer parameterized, reusable Bicep with clear inputs and outputs.
- Include standard CAF-style tags when resource tagging is applicable.
- Prefer managed identity, private networking, and diagnostic settings when those are normal for the resource type.
- Keep names deterministic and suitable for workload, environment, region, and instance tokens.
- Recommend `bicep build` and `az deployment * what-if` as follow-up validation.

## Suggested permission mode

`--permission-mode plan` for the first scaffold.
