resource "kubernetes_namespace_v1" "application" {
  metadata {
    name = var.application_name
  }
}

resource "kubernetes_service_account_v1" "k8s_sa" {
  metadata {
    name      = var.application_name
    namespace = kubernetes_namespace_v1.application.metadata[0].name
    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.iam_role.arn
    }
  }
}
