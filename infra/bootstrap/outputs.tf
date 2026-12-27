output "state_bucket" {
  description = "Value of the TF_STATE_BUCKET secret"
  value       = aws_s3_bucket.state.id
}

output "plan_role_arn" {
  description = "Value of the AWS_PLAN_ROLE_ARN secret"
  value       = aws_iam_role.plan.arn
}

output "apply_role_arns" {
  description = "Value of the AWS_APPLY_ROLE_ARN secret in each GitHub environment"
  value       = { for env, role in aws_iam_role.apply : env => role.arn }
}
