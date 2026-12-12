run "platform_endpoint" {
  command = plan
  variables {
    context = {}
    host    = "journal.platform.svc.cluster.local"
    port    = 6380
  }
  assert {
    condition     = output.result.values.host == "journal.platform.svc.cluster.local" && output.result.values.port == 6380 && length(output.result.resources) == 0
    error_message = "Bind the platform-owned endpoint and port."
  }
}
