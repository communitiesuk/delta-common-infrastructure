variable "playwright_geo_rule" {
  type = object({
    arn         = string
    header_name = string
  })
  default = null
}

resource "aws_wafv2_web_acl" "mailhog" {
  count = var.playwright_geo_rule == null ? 0 : 1
  name  = "mailhog-${var.environment}"
  scope = "REGIONAL"

  default_action {
    allow {}
  }

  data_protection_config {
    data_protection {
      action = "SUBSTITUTION"
      field {
        field_type = "SINGLE_HEADER"
        field_keys = [var.playwright_geo_rule.header_name]
      }
    }
  }

  rule {
    name     = "playwright-geo"
    priority = 0

    override_action {
      none {}
    }

    statement {
      rule_group_reference_statement {
        arn = var.playwright_geo_rule.arn
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "mailhog-${var.environment}-playwright-geo"
      sampled_requests_enabled   = false
    }
  }

  rule {
    name     = "aws-managed-bad-inputs"
    priority = 1

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "mailhog-${var.environment}-bad-inputs"
      sampled_requests_enabled   = false
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "mailhog-${var.environment}"
    sampled_requests_enabled   = false
  }
}

resource "aws_wafv2_web_acl_association" "mailhog" {
  count        = var.playwright_geo_rule == null ? 0 : 1
  resource_arn = aws_lb.main.arn
  web_acl_arn  = aws_wafv2_web_acl.mailhog[0].arn
}
