@export()
type sapApplicationSettings = {
  product: 's4hana' | 'bw4hana'
  @minLength(1)
  client_prefixes: string[]
  @minLength(2)
  dispatcher_ips: string[]
  web_vip: string
  ers_vip: string
  shared_export: string
}
