variable "number_of_public_subnets" {
  description = "Number of public subnets. Must be at least 2 and no more than the number of availability zones in the current region."
  type        = number
  default     = 3
}

variable "number_of_ad_subnets" {
  type    = number
  default = 2
}

variable "vpc_cidr_block" {
  type    = string
  default = "10.0.0.0/16"
}

variable "environment" {
  type = string
}

variable "ssh_cidr_allowlist" {
  description = "CIDR"
  type        = list(string)
}

variable "private_dns_domain" {
  default = "vpc.local"
}

variable "open_ingress_cidrs" {
  description = "Extra CIDRs to allow ingress through the default VPC ACL, for example, from a trusted peered VPC"
  type        = list(string)
  default     = []
}

variable "cidr_blocklist" {
  description = "CIDRs to specifically prohibit access though the VPC ACL"
  type        = list(string)
  default     = []
}

variable "ecr_repo_account_id" {
  type = string
}

variable "number_of_vpc_endpoint_subnets" {
  default = 3
  type    = number
}

variable "mailhog_subnet" {
  type    = bool
  default = false
}

variable "auth_server_domains" {
  type        = list(string)
  description = "To allow through firewall for API"
}

variable "playwright_target_domains" {
  description = "HTTPS test endpoints for the Playwright subnet. An empty list disables the subnet."
  type        = list(string)
  default     = []
}

variable "apply_aws_shield_to_nat_gateway" {
  type = bool
}

variable "firewall_cloudwatch_log_expiration_days" {
  type = number
}

variable "vpc_flow_cloudwatch_log_expiration_days" {
  type = number
}

variable "alarms_sns_topic_arn" {
  description = "SNS topic ARN to send alarm notifications to"
  type        = string
}

variable "security_alarms_sns_topic_arn" {
  description = "SNS topic ARN to send security alarm notifications to"
  type        = string
}

variable "attack_iq_testing_domains" {
  description = "List of domains to allow through the Network Firewall for AttackIQ security testing purposes. See DT-527"
  type        = list(string)
  default     = []
}
