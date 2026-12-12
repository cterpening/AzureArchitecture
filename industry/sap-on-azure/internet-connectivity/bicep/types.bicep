@export()
type edgeConfig = {
  name: string
  region: string
  hub_resource_group: string
  hub_vnet_name: string
  waf_subnet: string
  firewall_policy_id: string
  firewall_public_ip: string
  firewall_private_ip: string
  secret_uri: string
  secret_resource_id: string
  hostname: string
  @minLength(2)
  dispatcher_ips: string[]
  perimeter_vnet_id: string
  router_ip: string
  connector_ip: string
  @minLength(1)
  vendor_networks: string[]
  @minLength(1)
  sap_app_ips: string[]
  @minLength(1)
  btp_hosts: string[]
  workspace_id: string
  @minValue(100)
  @maxValue(65000)
  rule_group_priority: int
}
