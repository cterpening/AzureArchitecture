# /kube-manifest-review

Review the current Kubernetes manifest change for safety and deployability.

## Prompt template

Inspect the changed Kubernetes manifests and:

- Review identity, RBAC, probes, resources, and exposure.
- Flag likely rollout or policy issues.
- Recommend the narrowest useful validation command or diff.

## Suggested permission mode

`--permission-mode plan`.
