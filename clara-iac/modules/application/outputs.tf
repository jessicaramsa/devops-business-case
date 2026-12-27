output "namespace" {
  description = "Kubernetes namespace of the application"
  value       = kubernetes_namespace_v1.application.metadata[0].name
}

output "role_arn" {
  description = "IAM role assumed by application's service account"
  value       = aws_iam_role.iam_role.arn
}

output "bucket_name" {
  description = "S3 bucket name"
  value       = aws_s3_bucket.bucket.id
}
