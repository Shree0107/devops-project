# Two nodes in two zones, so the app survives the loss of one node.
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
    key          = "prod/terraform.tfstate"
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
      Environment = "prod"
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
  name   = "devops-prod"
  cidr   = "10.30.0.0/16"
}

module "eks" {
  source              = "../../modules/eks"
  name                = "devops-prod"
  subnet_ids          = module.network.subnet_ids
  node_count          = 2
  admin_cidr          = var.admin_cidr
  admin_principal_arn = var.admin_principal_arn
}

output "kubeconfig_command" {
  description = "Run this to connect kubectl"
  value       = "aws eks update-kubeconfig --region eu-west-3 --name ${module.eks.cluster_name}"
}
