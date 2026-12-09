output "workspace_id" {
  value = try(module.workspace_main[0].resource_id, null)
}

output "workspace_customer_id" {
  value = nonsensitive(one(module.workspace_main[*].resource.workspace_id))
}
