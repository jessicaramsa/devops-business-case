data "aws_availability_zones" "zones" {}

# VPC for EKS
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "5.17.0"

  name                    = var.vpc_name
  cidr                    = var.vpc_cidr
  azs                     = var.vpc_regions
  private_subnets         = var.vpc_private_subnets
  public_subnets          = var.vpc_public_subnets
  map_public_ip_on_launch = var.vpc_map_public_ip_on_launch
  enable_nat_gateway      = true
  enable_dns_hostnames    = true

  tags = {
    "kubernetes.io/cluster/${var.eks_cluster_name}" = "shared"
  }
}
