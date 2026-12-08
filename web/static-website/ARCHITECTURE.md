# Static Web Apps host starter: boundaries and data flow

The templates provision a host shell. They do not deliver the full Static Web Apps plus API pattern.

```text
Provisioned:             Azure Static Web Apps host + optional domain registration
Optional supporting IaC: Workspace + Application Insights (different defaults)
Not provisioned:          DNS record, TLS binding validation, content workflow, API

After separate setup:
Browser -> Static Web Apps default hostname or validated custom hostname
        -> Deployed static content
        -> /api only if a supported backend has been added and deployed
```

## Name and deployment

Use matching Free or Standard tier and size values, and select a supported service region. The resource-group region and Static Web Apps region are independent. Optional custom-domain registration still requires operator-managed DNS and validation. Don't use a placeholder hostname beyond offline testing.

A content deployment is separate. A GitHub Actions or Azure Pipelines workflow needs to build the appropriate output and deploy it with an authorized credential. The Bicep host skips workflow generation; Terraform supplies no repository binding. Test static routes and auth after deploying content. Add managed or linked APIs only after checking the service tier, region and runtime requirements in [Microsoft's service documentation](https://learn.microsoft.com/en-us/azure/static-web-apps/overview#key-features).

## Security and observability

Do not expose deployment tokens in ARM outputs, build logs, or public files. Terraform marks its existing output sensitive, which suppresses ordinary display but does not remove it from state. Handle the state backend accordingly. The unattached Terraform identity is not an authentication or network control.

Terraform exports host HTTP and diagnostic logs to its optional workspace. Instrument application code separately to produce application telemetry in Application Insights. No diagnostics target for a Storage account is included: this starter does not provision one. The [CAF integration guide](bicep/CAF_INTEGRATION_GUIDE.md) describes a different design, not the behavior of this template.
