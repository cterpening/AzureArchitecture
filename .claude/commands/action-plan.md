# /action-plan

Prepare a GitHub Actions workflow change plan for the current automation task.

## Prompt template

Inspect the requested automation change and propose the smallest workflow update that satisfies it.

- Prefer reusable workflows and clear job boundaries.
- Call out permissions, secrets, and environment assumptions.

## Suggested permission mode

`--permission-mode plan`.
