variable "name" {
  description = "Cluster name"
  type        = string
}

variable "subnet_ids" {
  description = "Subnets in at least two zones"
  type        = list(string)
}

variable "node_count" {
  description = "Number of worker nodes"
  type        = number
}

variable "admin_cidr" {
  description = "The only public address range that can reach the Kubernetes API"
  type        = string
  sensitive   = true
  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && !endswith(var.admin_cidr, "/0")
    error_message = "Use your own address with /32 at the end. The whole internet is not allowed."
  }
}

variable "admin_principal_arn" {
  description = "IAM user or role that administers the cluster with kubectl"
  type        = string
  sensitive   = true
}

variable "kubernetes_version" {
  description = "Version in standard support, because extended support costs more"
  type        = string
  default     = "1.37"
}

variable "instance_type" {
  description = "Size of the worker nodes"
  type        = string
  default     = "t3.large"
}
