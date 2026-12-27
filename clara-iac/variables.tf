# defaults
variable "default_region" {
  type        = string
  description = "Default AWS region"
}

# vpc variables
variable "vpc_name" {
  type        = string
  description = "VPC name"
}

variable "vpc_cidr" {
  type        = string
  description = "VPC CIDR"
}

variable "vpc_regions" {
  type        = list(string)
  description = "VPC Regions"
}

variable "vpc_private_subnets" {
  type        = list(string)
  description = "VPC private subnets"
}

variable "vpc_public_subnets" {
  type        = list(string)
  description = "VPC public subnets"
}

variable "vpc_map_public_ip_on_launch" {
  type        = bool
  description = "VPC map public IP on launch"
}

# eks variables
variable "eks_cluster_name" {
  type        = string
  description = "EKS cluster name"
}

variable "eks_cluster_version" {
  type        = string
  description = "EKS cluster version"
}

variable "eks_desired_capacity" {
  type        = number
  description = "EKS cluster desired capacity"
}

variable "eks_max_capacity" {
  type        = number
  description = "EKS cluster max capacity"
}

variable "eks_min_capacity" {
  type        = number
  description = "EKS cluster min capacity"
}

variable "eks_instance_types" {
  type        = list(string)
  description = "EKS cluster instance types"
}

variable "eks_capacity_type" {
  type        = string
  description = "EKS cluster capacity type"
}

variable "eks_environment" {
  type        = string
  description = "EKS cluster environment"
}

# applications
variable "applications" {
  type = map(object({
    bucket_name = string
  }))
  description = "Application names"
}
