terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.92"
    }

    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.35"
    }
  }

  backend "s3" {
    bucket = "devops-business-case"
    key    = "clara-iac.tfstate"
    region = "us-east-1"
  }

  required_version = ">= 1.3.2"
}
