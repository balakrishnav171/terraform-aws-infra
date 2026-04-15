variable "environment"           { type = string }
variable "vpc_id"                { type = string }
variable "private_subnet_ids"    { type = list(string) }
variable "eks_security_group_id" { type = string }
variable "db_name"               { type = string }
variable "db_engine"             { type = string; default = "postgres" }
variable "db_engine_version"     { type = string; default = "16.2" }
variable "db_instance_class"     { type = string; default = "db.t3.medium" }
variable "db_storage_gb"         { type = number; default = 20 }
variable "multi_az"              { type = bool;   default = false }
variable "backup_retention_days" { type = number; default = 7 }
