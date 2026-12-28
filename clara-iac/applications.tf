module "application" {
  source   = "./modules/application"
  for_each = var.applications

  application_name  = each.key
  bucket_name       = each.value.bucket_name
  cluster_name      = module.eks.cluster_name
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider     = module.eks.oidc_provider

  tags = {
    Environment = var.eks_environment
    Application = each.key
  }
}
