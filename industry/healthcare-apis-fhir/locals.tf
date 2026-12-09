locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-healthcare-apis-fhir-${var.environment}"
  log_analytics_name  = "log-healthcare-apis-fhir-${var.environment}"
  identity_name       = "id-healthcare-apis-fhir-${var.environment}"

  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  name_candidates = {
    workspace = "hdws${var.project_name}${var.environment}${local.resource_suffix}"
    fhir      = "fhir-${var.project_name}-${var.environment}-${local.resource_suffix}"
    dicom     = "dicom-${var.project_name}-${local.resource_suffix}"
    storage   = "stfhir${var.project_name}${local.resource_suffix}"
    vault     = "kv-${var.project_name}-${local.resource_suffix}"
  }
  resource_names = {
    for key, name in local.name_candidates : key => length(name) <= 24 ? name : "${substr(name, 0, 11)}${substr(sha256(name), 0, 13)}"
  }
  fhir_url = "https://${local.resource_names["workspace"]}-${local.resource_names["fhir"]}.fhir.azurehealthcareapis.com"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "PHI"
  }, var.tags)
}