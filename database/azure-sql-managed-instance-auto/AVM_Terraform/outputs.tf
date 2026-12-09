output "sql_mi_fqdn" {
  value = nonsensitive(module.instance_primary.resource.fqdn)
}
