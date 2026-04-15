variable "environment"                 { type = string }
variable "vpc_id"                      { type = string }
variable "eks_cluster_name"            { type = string }
variable "alert_email"                 { type = string; default = "" }
variable "cloudwatch_retention_days"   { type = number; default = 30 }
variable "enable_cost_anomaly_alerts"  { type = bool;   default = true }
variable "monthly_budget_usd"          { type = number; default = 3000 }
