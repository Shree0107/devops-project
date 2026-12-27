# One node, created for the demo and destroyed the same day.
terraform {
  required_version = ">= 1.11"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
  # The bucket name is passed at init, because it contains the AWS account number.
  backend "s3" {
    key          = "dev/terraform.tfstate"
    region       = "eu-west-3"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "eu-west-3"
  default_tags {
    tags = {
      Project     = "devops-project"
      Environment = "dev"
      ManagedBy   = "terraform"
    }
  }
}

variable "admin_cidr" {
  description = "Your public address followed by /32"
  type        = string
  sensitive   = true
}

variable "admin_principal_arn" {
  description = "IAM user or role that uses kubectl"
  type        = string
  sensitive   = true
}

module "network" {
  source = "../../modules/network"
  name   = "devops-dev"
  cidr   = "10.20.0.0/16"
}

module "eks" {
  source              = "../../modules/eks"
  name                = "devops-dev"
  subnet_ids          = module.network.subnet_ids
  node_count          = 1
  admin_cidr          = var.admin_cidr
  admin_principal_arn = var.admin_principal_arn
}

output "kubeconfig_command" {
  description = "Run this to connect kubectl"
  value       = "aws eks update-kubeconfig --region eu-west-3 --name ${module.eks.cluster_name}"
}
