variable "site_code" {
  description = "Two-character site code for distinct production and recovery SAP hosts."
  type        = string
  default     = ""
  validation {
    condition     = can(regex("^([a-z0-9]{2})?$", var.site_code))
    error_message = "Use an empty site code or two lowercase letters or digits."
  }
}

variable "landscape_networking" {
  description = "Enable the SAP landscape cluster, load balancer probe and inter-tier paths."
  type        = bool
  default     = false
}

variable "replication_peer_prefix" {
  description = "Paired SAP HANA instance 00 database subnet for cross-region system replication."
  type        = string
  default     = null
  validation {
    condition     = var.replication_peer_prefix == null || can(cidrhost(var.replication_peer_prefix, 0))
    error_message = "Supply a partner database subnet CIDR."
  }
}
