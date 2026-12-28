default_region = "us-east-1"

# vpc
vpc_name                    = "payments-service-vpc-mx"
vpc_cidr                    = "10.0.0.0/16"
vpc_regions                 = ["us-east-1a", "us-east-1b"]
vpc_private_subnets         = ["10.0.1.0/24", "10.0.2.0/24"]
vpc_public_subnets          = ["10.0.101.0/24", "10.0.102.0/24"]
vpc_map_public_ip_on_launch = true

# eks
eks_cluster_name     = "payments-service-mx"
eks_cluster_version  = "1.35"
eks_desired_capacity = 1
eks_max_capacity     = 2
eks_min_capacity     = 1
eks_instance_types   = ["t3.micro"]
eks_capacity_type    = "SPOT"
eks_environment      = "development"

# applications
applications = {
  payments-service = {
    bucket_name = "clara-payments-service-mx"
  }
}
