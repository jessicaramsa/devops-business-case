default_region = "us-west-2"

# vpc
vpc_name                    = "payments-service-vpc-br"
vpc_cidr                    = "10.1.0.0/16"
vpc_regions                 = ["us-west-2a", "us-west-2b"]
vpc_private_subnets         = ["10.1.1.0/24", "10.1.2.0/24"]
vpc_public_subnets          = ["10.1.101.0/24", "10.1.102.0/24"]
vpc_map_public_ip_on_launch = true

# eks
eks_cluster_name     = "payments-service-br"
eks_cluster_version  = "1.35"
eks_desired_capacity = 1
eks_max_capacity     = 2
eks_min_capacity     = 1
eks_instance_types   = ["t3.small"]
eks_capacity_type    = "SPOT"
eks_environment      = "development"

# applications
applications = {
  payments-service = {
    bucket_name = "clara-payments-service-br"
  }
}

