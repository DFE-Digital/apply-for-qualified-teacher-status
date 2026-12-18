variable "app_environment" {
  type = string
}

variable "app_replicas" {
  type        = number
  description = "Number of replicas of the web app"
  default     = 1
}

variable "worker_memory_max" {
  type    = string
  default = "1Gi"
}

variable "app_suffix" {
  type    = string
  default = ""
}

variable "azure_resource_prefix" {
  type = string
}

variable "azure_maintenance_window" {
  type = object({
    day_of_week  = number
    start_hour   = number
    start_minute = number
  })
  default = null
}

variable "azure_sp_credentials_json" {
  type    = string
  default = null
}

variable "cluster" {
  type = string
}

variable "config_short" {
  type = string
}

variable "deploy_azure_backing_services" {
  type    = string
  default = true
}

variable "docker_image" {
  type = string
}

variable "enable_logit" {
  type    = bool
  default = false
}

variable "enable_monitoring" {
  type    = bool
  default = true
}

variable "alert_window_size" {
  type     = string
  nullable = false
  default  = "PT5M"
  validation {
    condition     = contains(["PT1M", "PT5M", "PT15M", "PT30M", "PT1H", "PT6H", "PT12H"], var.alert_window_size)
    error_message = "The alert_window_size must be one of: PT1M, PT5M, PT15M, PT30M, PT1H, PT6H, PT12H"
  }
  description = "The period of time that is used to monitor alert activity e.g. PT1M, PT5M, PT15M, PT30M, PT1H, PT6H, PT12H. The interval between checks is adjusted accordingly."
}

variable "external_hostname" {
  type    = string
  default = null
}

variable "namespace" {
  type = string
}

variable "service_short" {
  type = string
}

variable "uploads_container_delete_retention_days" {
  default = 7
  type    = number
}

variable "uploads_storage_environment_tag" {
  type = string
}

variable "uploads_storage_account_name" {
  type    = string
  default = null
}

variable "bigquery_federated_auth" {
  type        = bool
  default     = false
  description = "Configure environment variable to let dfe-analytics use federated authentication"
}

variable "run_as_non_root" {
  type        = bool
  default     = true
  description = "Whether to enforce that containers must run as non-root user"
}

variable "postgres_version" { default = 17 }
variable "postgres_flexible_server_sku" { default = "B_Standard_B1ms" }
variable "pg_airbyte_enabled" { default = false }

locals {
  environment_variables = merge(
    yamldecode(file("${path.module}/config/${var.app_environment}/variables.yml")),
    {
      BIGQUERY_AIRBYTE_DATASET   = var.airbyte_enabled ? local.gcp_dataset_name : null
      AIRBYTE_SERVER_URL         = var.airbyte_enabled ? "https://airbyte-${var.namespace}.${module.cluster_data.ingress_domain}" : null
      BIGQUERY_HIDDEN_POLICY_TAG = var.airbyte_enabled ? "projects/apply-for-qts-in-england/locations/europe-west2/taxonomies/5456044749211275650/policyTags/2399328962407973209" : null
      AIRBYTE_INTERNAL_DATASET   = var.airbyte_enabled ? "${local.gcp_dataset_name}_internal" : null
    }
  )
}
