##############################################
# General
##############################################

variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name of the project, used for resource naming and tagging"
  type        = string
}

variable "environment" {
  description = "Deployment environment (e.g. dev, staging, production)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "production"], var.environment)
    error_message = "Environment must be one of: dev, staging, production."
  }
}

##############################################
# API Gateway
##############################################

variable "api_name" {
  description = "Name of the API Gateway REST API"
  type        = string
}

variable "api_description" {
  description = "Description of the API Gateway REST API"
  type        = string
  default     = "API Gateway managed by Terraform"
}

variable "api_protocol_type" {
  description = "API protocol type. Use REST for REST API or HTTP for HTTP API"
  type        = string
  default     = "REST"

  validation {
    condition     = contains(["REST", "HTTP"], var.api_protocol_type)
    error_message = "API protocol type must be either REST or HTTP."
  }
}

variable "stage_name" {
  description = "Name of the API Gateway deployment stage"
  type        = string
  default     = "v1"
}

variable "endpoint_type" {
  description = "API Gateway endpoint type (EDGE, REGIONAL, or PRIVATE)"
  type        = string
  default     = "REGIONAL"

  validation {
    condition     = contains(["EDGE", "REGIONAL", "PRIVATE"], var.endpoint_type)
    error_message = "Endpoint type must be one of: EDGE, REGIONAL, PRIVATE."
  }
}

##############################################
# Custom Domain
##############################################

variable "domain_name" {
  description = "Custom domain name for the API Gateway (e.g. api.example.com)"
  type        = string
}

variable "hosted_zone_id" {
  description = "Route53 hosted zone ID for the custom domain"
  type        = string
}

variable "base_path" {
  description = "Base path mapping for the custom domain (empty string for root)"
  type        = string
  default     = ""
}

##############################################
# Lambda Authorizer
##############################################

variable "authorizer_lambda_timeout" {
  description = "Timeout in seconds for the Lambda authorizer function"
  type        = number
  default     = 10
}

variable "authorizer_lambda_memory" {
  description = "Memory size in MB for the Lambda authorizer function"
  type        = number
  default     = 128
}

variable "authorizer_ttl_seconds" {
  description = "Time-to-live (TTL) in seconds for cached authorizer results"
  type        = number
  default     = 300
}

variable "authorizer_environment_variables" {
  description = "Environment variables for the Lambda authorizer function. Use TOKEN_SECRET for JWT validation or VALID_TOKENS for static token validation"
  type        = map(string)
  default = {
    LOG_LEVEL = "INFO"
  }
  sensitive = true
}

##############################################
# Throttling & Logging
##############################################

variable "throttling_rate_limit" {
  description = "API Gateway throttling rate limit (requests per second)"
  type        = number
  default     = 100
}

variable "throttling_burst_limit" {
  description = "API Gateway throttling burst limit"
  type        = number
  default     = 50
}

variable "access_log_retention_days" {
  description = "Number of days to retain API Gateway access logs in CloudWatch"
  type        = number
  default     = 30
}
