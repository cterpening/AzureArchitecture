# /aks-deploy-check

Review AKS deployment readiness for the current change.

## Prompt template

Inspect the changed manifests, charts, or deployment scripts and:

- Check identity, networking, and workload configuration.
- Call out prerequisites for ingress, DNS, and scaling.
- Recommend the narrowest safe validation sequence.

## Suggested permission mode

`--permission-mode plan`.
