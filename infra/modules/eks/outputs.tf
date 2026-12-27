output "cluster_name" {
  description = "Name to use with aws eks update-kubeconfig"
  value       = aws_eks_cluster.this.name
}
