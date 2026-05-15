# /scaffold-module

Scaffold a reusable Bicep module for the requested resource pattern.

## Prompt template

Create a Bicep module for `$ARGUMENTS`.

- Prefer explicit parameters and small, useful outputs.
- Include tagging, identity, and diagnostics when those are common for the resource type.
- Recommend `bicep build` and `what-if` as validation steps.

## Suggested permission mode

`--permission-mode plan`.
