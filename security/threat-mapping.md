# Map threats to an existing environment

Use this worksheet with the people who operate the workload. The output is a dated diagram and a list of defensive controls to verify. Microsoft's example spans on-premises systems, Microsoft 365 and Azure. Choose the actual boundary and services for your assessment. [Microsoft Architecture Center guidance](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/map-threats-it-environment)

1. Record the workload, assessment date, data owner and system owner. Draw the identities, devices, applications, data stores and network connections that participate in its critical flows.
2. Mark each trust boundary. Label the identity used on each crossing, the data that crosses it and the team responsible for authorizing access.
3. Select relevant threat scenarios from the workload's risk register or MITRE ATT&CK. Attach each scenario to a specific asset or crossing and record the control intended to prevent, detect or recover from it.
4. Ask the control owner for evidence. Record its date, gaps and the next action. Revisit the diagram when identities, connectivity or sensitive data flows change.

| Asset or flow | Defensive question | Evidence to review | Owner and follow-up |
| --- | --- | --- | --- |
| Example: administrator sign-in to a production subscription | Which controls protect privileged access, and who reviews unexpected sign-ins? | Conditional Access policy scope, role assignment and a redacted sign-in or access-review record | Identity team verifies coverage and records the review date |
| Example: application identity reading a private data store | Which data can the identity read, and how would the team notice atypical access? | Effective data permissions, diagnostic settings and a redacted record from an approved test request | Application and data owners reconcile expected access |

Keep tenant-specific diagrams and evidence in the workload's restricted review location. This repository tracks the article as guidance. [Inventory method](../catalog/site-coverage.md#private-architecture-center-inventory)
