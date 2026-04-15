variable "environment"          { type = string }
variable "vpc_id"               { type = string }
variable "private_subnet_ids"   { type = list(string) }
variable "cluster_name"         { type = string }
variable "cluster_version"      { type = string; default = "1.29" }
variable "enable_irsa"          { type = bool;   default = true }
variable "node_groups" {
  type = map(object({
    instance_types = list(string)
    min_size       = number
    max_size       = number
    desired_size   = number
    capacity_type  = string
  }))
}
