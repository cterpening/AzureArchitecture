# Verify a firewall telemetry export for a TIC 3.0 pilot

This companion sends Azure Firewall network-rule logs to a pilot event hub. A receiver reconciles two independently recorded test flows with the messages it reads at the destination. The receipt includes the firewall event time, broker enqueue time, partition, sequence number and a SHA-256 digest for each matched record. An agency control owner chooses the applicable TIC 3.0 use case, evidence requirements and authorized receiver. [Microsoft TIC 3.0 architecture](https://learn.microsoft.com/azure/architecture/networking/architecture/trusted-internet-connections)

Use an existing pilot firewall and a dedicated Standard or Premium Event Hubs namespace in the same region. The Bicep entry point expects both resources in its target resource group. Allow Azure Monitor to reach the destination and supply the name of an existing namespace authorization rule with Manage, Send and Listen claims for the diagnostic setting. The deployment creates a dedicated user-assigned managed identity with the Data Receiver role scoped to the pilot hub. Attach it to the Azure collector host and set AZURE_CLIENT_ID to the receiver client ID from the deployment outputs. The deployment creates a two-partition hub, retains records for 48 hours, and creates the `agency-witness` consumer group. Check the firewall's available diagnostic setting slots first. [Azure Monitor prerequisites](https://learn.microsoft.com/azure/azure-monitor/platform/diagnostic-settings#destination-limitations)

Apply either [Terraform](terraform/main.tf) or [Bicep](bicep/main.bicep). Choose one permitted and one denied IPv4 TCP or UDP flow involving authorized test endpoints. Record the actual firewall resource ID, UTC exercise window and both endpoint tuples in a copy of [the example profile](profile.example.json). The example addresses are reserved for documentation. Perform the two flows during the recorded window using the specified source ports. A control owner can retain this independent profile before collecting the destination receipt.

Install `azure-identity`, `azure-eventhub` and `aiohttp` on the collector host, use the collector host's managed identity and run `python receipt.py profile.local.json --namespace <namespace-label> --wait-seconds 300`. Preserve the JSON output with the profile and source observations. Exit code 2 identifies missing witnesses. The collector filters by resource, category, UTC window, addresses, ports, protocol and action. Allow time for Azure Monitor delivery. Rerun within the retention window to reproduce a receipt. This pilot uses the documented `AzureFirewallNetworkRule` diagnostic message format. [Azure Firewall log schema](https://learn.microsoft.com/azure/firewall/firewall-structured-logs)

Run `terraform test` after initialization in `terraform/`, then `python tests/check_infra.py --bicep bicep` and `python tests/check_receiver.py`. To exercise receipt handling locally, install `kafka-python==3.0.13` and run `python tests/broker_drill.py` with Docker. The drill sends representative firewall records through a two-partition Kafka broker, checks durable offsets after an independent consumer reads them, and rejects a stale flow, wrong resource, wrong source port and late delivery. Live Azure Monitor export, receipt at the agency destination and acceptance against the agency's selected TIC profile require the tenant pilot.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
