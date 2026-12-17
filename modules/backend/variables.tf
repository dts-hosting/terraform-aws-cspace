data "aws_region" "current" {}
data "aws_s3_bucket" "codebuild_bucket" {
  bucket = local.codebuild_input_bucket
}

variable "assign_public_ip" {
  default = false
}

variable "capacity_provider" {
  default = "FARGATE"
}

variable "cluster_id" {
  description = "ECS cluster id"
}

variable "codebuild_input_bucket" {
  description = "S3 bucket for CodeBuild input source"
}

variable "collectionspace_memory_mb" {
  default = 2048
}

variable "container_port" {
  description = "CollectionSpace service port"
  default     = 8180
}

variable "cpu" {
  default = 1024
}

variable "cpu_architecture" {
  default     = null
  description = "ECS task CPU architecture. Valid values are X86_64 and ARM64. Leave null (default) to omit runtime_platform: ECS/EC2 selects the matching image from a multiarch repo per instance type, and Fargate defaults to X86_64. Set explicitly (typically ARM64) for Fargate on Graviton."

  validation {
    condition     = var.cpu_architecture == null || contains(["X86_64", "ARM64"], var.cpu_architecture)
    error_message = "cpu_architecture must be either X86_64 or ARM64."
  }
}

variable "create_db" {
  default = true
}

variable "cspace_ui_build" {
  default = false
}

variable "enable_periodic_build" {
  type        = bool
  default     = false
  description = "When true, create a CloudWatch schedule that triggers the CodeBuild project on the given cron (e.g. for dev)."
}

variable "extra_hosts" {
  description = "Additional hosts for routing via host header condition"
  default     = []
}

variable "health_check_attempts" {
  default = 10
}

variable "health_check_interval" {
  default = 60
}

variable "health_check_path" {
  default = "/cspace-services/systeminfo"
}

variable "iam_ecs_task_role_arn" {
  description = "ARN for ECS task role"
}

variable "img" {
  description = "CSpace backend docker img"
}

variable "instances" {
  default = 1
}

variable "listener_arn" {
  description = "ALB (https) listener arn"
}

variable "name" {
  description = "AWS ECS resources name/alias (service name, task definition name etc.)"
}

variable "network_mode" {
  default = "awsvpc"
}

variable "periodic_build_schedule" {
  type        = string
  default     = "cron(0 6 * * ? *)"
  description = "Cron expression for the periodic build (default daily at 06:00 UTC). Used only when enable_periodic_build is true."
}

variable "pathname_override" {
  default     = null
  description = "Specify the pathname component for routing single tenant/profile deployments"
}

variable "placement_strategies" {
  description = "Placement strategies (does not apply when capacity provider is FARGATE)"
  default = {
    pack-by-memory = {
      field = "memory"
      type  = "binpack"
    }
  }
}

variable "port" {
  description = "CSpace backend port"
  default     = 8080
}

variable "profiles" {
  description = "List of profiles to support"
  default     = []
}

variable "requires_compatibilities" {
  default = ["FARGATE"]
}

variable "s3_bucket" {
  default     = null
  description = "Storage bucket name, required when s3_bucket_managed is true."
  type        = string
}

variable "s3_bucket_managed" {
  default     = false
  description = "Whether terraform-aws-cspace manages the storage bucket. Leave false until the existing bucket has been imported."
  type        = bool
}

variable "s3_expiration_days" {
  default     = 0
  description = "Number of days to wait before expiring object in S3. Use `0` for no expiration."
  type        = number
}

variable "s3_replication_enabled" {
  default     = false
  description = "Whether to replicate the storage bucket to a backup bucket. Only applies when s3_bucket_managed is true."
  type        = bool
}

variable "security_group_id" {
  description = "Security group id"
}

variable "sns_topic_arn" {
  description = "SNS topic ARN"
}

variable "subdomain_override" {
  description = "Specify the subdomain name component for routing single tenant/profile deployments"
  default     = null
}

variable "subnets" {
  description = "Subnets"
}

variable "tags" {
  default = {}
}

variable "target_type" {
  default = "ip"
}

variable "catalina_opts" {
  default     = ""
  description = "CATALINA_OPTS for the CollectionSpace JVM (heap, timezone). Set at runtime so image rebuilds are not required. When empty, built from timezone and collectionspace_memory_mb."
}

variable "task_memory_buffer_mb" {
  description = "Available task memory in excess of collectionspace_memory_mb"
  default     = 128
}

variable "task_memory_mb" {
  description = "Memory allocation for task (hard limit). Defaults to collectionspace_memory_mb."
  default     = null
}

variable "timezone" {
  description = "Timezone"
}

variable "vpc_id" {
  description = "VPC id"
}

variable "zone" {
  description = "Zone"
}

variable "zone_alias" {
  default     = ""
  description = "Zone alias (a.k.a. subdomain, e.g., 'dev' for dev.collectionspace.org)"
}
