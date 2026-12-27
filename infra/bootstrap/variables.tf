variable "region" {
  description = "AWS region for every resource"
  type        = string
  default     = "eu-west-3"
}

variable "github_repository" {
  description = "Only this GitHub repository can use the roles"
  type        = string
  default     = "Shree0107/devops-project"
}
