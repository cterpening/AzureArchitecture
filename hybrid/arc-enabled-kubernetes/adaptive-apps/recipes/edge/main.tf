variable "context" {
  type = any
}

output "result" {
  value = {
    resources = []
    values = {
      host = "site-journal.${var.context.runtime.kubernetes.namespace}.svc.cluster.local"
      port = 6379
    }
  }
}
