# Network Watcher flow logs

The [template](main.bicep) creates a sample VNet and subnet, attaches an NSG to the subnet, and enables VNet flow logs on the network. It also provisions a regional Network Watcher, a storage account with 30-day flow log retention, and a Log Analytics workspace for Traffic Analytics. These services can incur charges. Check for an existing Network Watcher in the selected region before previewing a deployment.

For an existing deployment of this starter that already has an NSG flow log, setting `useLegacyNsgFlowLog=true` preserves its original name and NSG target. The VNet log uses a distinct name. Switching back to the default during an incremental deployment can leave the old NSG log enabled. Review both flow logs and retire the old one as part of the migration. Azure stopped accepting new NSG flow logs after June 30, 2025. [Microsoft migration guidance](https://learn.microsoft.com/azure/network-watcher/nsg-flow-logs-overview)

From the repository root, run the offline test with `python networking/network-watcher/bicep/tests/validate.py --bicep bicep`. The suite verifies the default and legacy targets, names, conditional VNet and Traffic Analytics configuration.
