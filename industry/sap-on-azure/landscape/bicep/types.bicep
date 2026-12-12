@export()
type siteConfig = {
  sid: string
  tier: 'sandbox' | 'development' | 'quality' | 'preproduction' | 'production' | 'recovery'
  location: string
  vnet_id: string
  hub_id: string
  app_cidr: string
  workspace_id: string
  peer_id: string?
  replication_source: { id: string, location: string }?
}
