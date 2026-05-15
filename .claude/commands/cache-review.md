# /cache-review

Review workflow caching strategy for correctness and speed.

## Prompt template

Inspect the current workflow cache usage and:

- Identify overly broad or stale cache keys.
- Call out missing restore/save patterns.
- Prefer deterministic cache behavior over marginal speed hacks.

## Suggested permission mode

`--permission-mode plan`.
