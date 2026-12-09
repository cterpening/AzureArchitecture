output "primary_endpoint" {
  value = nonsensitive(module.namespace_primary.resource.endpoint)
}
