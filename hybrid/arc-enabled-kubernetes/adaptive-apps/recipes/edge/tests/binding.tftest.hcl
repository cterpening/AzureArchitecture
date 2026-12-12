run "site_endpoint" {
  command = plan
  variables {
    context = { runtime = { kubernetes = { namespace = "plant-west" } } }
  }
  assert {
    condition     = output.result.values.host == "site-journal.plant-west.svc.cluster.local" && output.result.values.port == 6379 && length(output.result.resources) == 0
    error_message = "Use the namespace-local journal at the edge."
  }
}
