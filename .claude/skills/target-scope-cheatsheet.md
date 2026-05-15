# Target Scope Cheatsheet

- Use `targetScope = 'resourceGroup'` for resource-group deployments.
- Use `targetScope = 'subscription'` for subscription-level resources such as role assignments or policy.
- Use `targetScope = 'managementGroup'` for landing zone or governance-level resources.
- Keep module scope explicit when crossing scopes.
