terraform {
  required_version = ">= 1.7.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.40"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.27"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.13"
    }
  }

  backend "s3" {
    bucket         = "tfstate-balakrishnav171"
    key            = "infra/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "terraform-lock"
  }
}

provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile

  default_tags {
    tags = {
      Project     = "terraform-aws-infra"
      ManagedBy   = "terraform"
      Owner       = "balakrishnav171"
      Environment = var.environment
    }
  }
}

# ─── Networking ────────────────────────────────────────────────────────────────
module "networking" {
  source = "./modules/networking"

  environment         = var.environment
  vpc_cidr            = var.vpc_cidr
  availability_zones  = var.availability_zones
  public_subnet_cidrs = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  enable_nat_gateway  = var.enable_nat_gateway
  single_nat_gateway  = var.environment != "prod"
}

# ─── Compute (EKS) ─────────────────────────────────────────────────────────────
module "compute" {
  source = "./modules/compute"

  environment        = var.environment
  vpc_id             = module.networking.vpc_id
  private_subnet_ids = module.networking.private_subnet_ids
  cluster_name       = "${var.project_name}-${var.environment}"
  cluster_version    = var.eks_cluster_version
  node_groups        = var.node_groups
  enable_irsa        = true
}

# ─── Database (RDS) ────────────────────────────────────────────────────────────
module "database" {
  source = "./modules/database"

  environment        = var.environment
  vpc_id             = module.networking.vpc_id
  private_subnet_ids = module.networking.private_subnet_ids
  db_name            = var.db_name
  db_engine          = var.db_engine
  db_engine_version  = var.db_engine_version
  db_instance_class  = var.db_instance_class
  db_storage_gb      = var.db_storage_gb
  multi_az           = var.environment == "prod"
  backup_retention_days = var.environment == "prod" ? 7 : 1
  eks_security_group_id = module.compute.cluster_security_group_id
}

# ─── Monitoring ────────────────────────────────────────────────────────────────
module "monitoring" {
  source = "./modules/monitoring"

  environment        = var.environment
  vpc_id             = module.networking.vpc_id
  eks_cluster_name   = module.compute.cluster_name
  alert_email        = var.alert_email
  cloudwatch_retention_days = var.environment == "prod" ? 90 : 14
  enable_cost_anomaly_alerts = true
  monthly_budget_usd = var.monthly_budget_usd
}
