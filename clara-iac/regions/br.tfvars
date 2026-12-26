default_region = "us-west-2"

# eks
eks_version = "20.33.1"
eks_cluster_name     = "payments-service-br"
eks_cluster_version  = "1.27"
eks_desired_capacity = 1
eks_max_capacity     = 2
eks_min_capacity     = 1
eks_instance_types   = ["t3.micro"]
eks_spot_price       = "0.02"
eks_capacity_type    = "SPOT"

# eks vpc
vpc_version = "5.17.0"
vpc_name = "payments-service"
vpc_cidr           = "10.0.0.0/16"
vpc_regions        = ["us-east-1a", "us-east-1b"]
vpc_public_subnets = ["10.0.1.0/24", "10.0.2.0/24"]
var.map_public_ip_on_launch = true
