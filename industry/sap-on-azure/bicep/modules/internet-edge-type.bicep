@export()
type internetEdgeConfig = {
  gateway_subnet: string
  @minLength(2)
  dispatcher_ips: string[]
  router_ip: string
  connector_ip: string
  @minLength(1)
  sap_app_ips: string[]
  perimeter_cidr: string
  firewall_ip: string
}
