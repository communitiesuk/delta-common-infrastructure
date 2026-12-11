variable "delta_playwright_geo_token" {
  type      = string
  sensitive = true

  validation {
    condition     = can(regex("^[0-9a-f]{64}$", var.delta_playwright_geo_token))
    error_message = "The Delta Playwright geo token must be 64 lowercase hexadecimal characters."
  }
}

variable "mailhog_playwright_geo_token" {
  type      = string
  sensitive = true

  validation {
    condition     = can(regex("^[0-9a-f]{64}$", var.mailhog_playwright_geo_token))
    error_message = "The MailHog Playwright geo token must be 64 lowercase hexadecimal characters."
  }
}

variable "playwright_geo_enforce" {
  type    = bool
  default = false
}

provider "aws" {
  alias  = "playwright_edge"
  region = "us-east-1"

  default_tags {
    tags = var.default_tags
  }
}

module "delta_playwright_geo_rule" {
  source = "../modules/playwright_geo_rule"
  providers = {
    aws = aws.playwright_edge
  }

  name    = "test-delta-playwright-geo"
  scope   = "CLOUDFRONT"
  token   = var.delta_playwright_geo_token
  enforce = var.playwright_geo_enforce
}

module "mailhog_playwright_geo_rule" {
  source = "../modules/playwright_geo_rule"

  name    = "test-mailhog-playwright-geo"
  scope   = "REGIONAL"
  token   = var.mailhog_playwright_geo_token
  enforce = var.playwright_geo_enforce
}
