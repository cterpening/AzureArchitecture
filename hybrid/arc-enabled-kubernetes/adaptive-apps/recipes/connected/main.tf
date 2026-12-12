variable "context" {
  type = any
}

variable "host" {
  description = "Private Redis-compatible endpoint provisioned by the connected platform."
  type        = string
}

variable "port" {
  type    = number
  default = 6379
}

output "result" {
  value = {
    resources = []
    values    = { host = var.host, port = var.port }
  }
}
