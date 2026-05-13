terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

locals {
  prefix = "jhon"
  common_tags = {
    Project     = "assignment-17-sqs-dlq"
    Owner       = "jhon"
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}
