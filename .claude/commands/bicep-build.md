# /bicep-build

Validate the current Bicep change with a build-first workflow.

## Prompt template

Inspect the changed Bicep files and:

- Run or propose `bicep build` for the touched scope.
- Summarize any syntax or type issues.
- Keep fixes narrow and rerun the same validation after each change.

## Suggested permission mode

`--permission-mode auto` when a local Bicep toolchain is available.
