terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

variable "name" {
  type = string
}

variable "scope" {
  type = string
}

variable "token" {
  type      = string
  sensitive = true
}

variable "enforce" {
  type = bool
}

locals {
  header_name = "x-delta-playwright-token"
}

resource "aws_wafv2_rule_group" "main" {
  name     = var.name
  scope    = var.scope
  capacity = 10

  rule {
    name     = "restrict-to-gb-ie-or-playwright"
    priority = 0

    action {
      dynamic "block" {
        for_each = var.enforce ? [1] : []
        content {}
      }
      dynamic "count" {
        for_each = var.enforce ? [] : [1]
        content {}
      }
    }

    statement {
      and_statement {
        statement {
          not_statement {
            statement {
              geo_match_statement {
                country_codes = ["GB", "IE"]
              }
            }
          }
        }
        statement {
          not_statement {
            statement {
              byte_match_statement {
                positional_constraint = "EXACTLY"
                search_string         = var.token
                field_to_match {
                  single_header {
                    name = local.header_name
                  }
                }
                text_transformation {
                  priority = 0
                  type     = "NONE"
                }
              }
            }
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = var.name
      sampled_requests_enabled   = false
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = var.name
    sampled_requests_enabled   = false
  }
}

output "arn" {
  value = aws_wafv2_rule_group.main.arn
}

output "header_name" {
  value = local.header_name
}
