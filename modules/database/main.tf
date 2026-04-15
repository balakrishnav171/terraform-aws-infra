locals {
  db_identifier = "${var.environment}-${var.db_name}"
}

# ─── Subnet Group ──────────────────────────────────────────────────────────────
resource "aws_db_subnet_group" "main" {
  name       = "${local.db_identifier}-subnet-group"
  subnet_ids = var.private_subnet_ids
  tags       = { Name = "${local.db_identifier}-subnet-group" }
}

# ─── Security Group ────────────────────────────────────────────────────────────
resource "aws_security_group" "rds" {
  name        = "${local.db_identifier}-sg"
  description = "RDS security group for ${local.db_identifier}"
  vpc_id      = var.vpc_id

  ingress {
    from_port       = var.db_engine == "postgres" ? 5432 : 3306
    to_port         = var.db_engine == "postgres" ? 5432 : 3306
    protocol        = "tcp"
    security_groups = [var.eks_security_group_id]
    description     = "Allow EKS nodes to connect to RDS"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${local.db_identifier}-sg" }
}

# ─── Random password ───────────────────────────────────────────────────────────
resource "random_password" "db" {
  length  = 24
  special = false
}

resource "aws_secretsmanager_secret" "db_password" {
  name                    = "${local.db_identifier}/password"
  recovery_window_in_days = 7
}

resource "aws_secretsmanager_secret_version" "db_password" {
  secret_id     = aws_secretsmanager_secret.db_password.id
  secret_string = jsonencode({
    username = "dbadmin"
    password = random_password.db.result
  })
}

# ─── Parameter Group ───────────────────────────────────────────────────────────
resource "aws_db_parameter_group" "main" {
  name   = "${local.db_identifier}-params"
  family = var.db_engine == "postgres" ? "postgres${split(".", var.db_engine_version)[0]}" : "mysql8.0"

  dynamic "parameter" {
    for_each = var.db_engine == "postgres" ? [
      { name = "log_connections", value = "1" },
      { name = "log_disconnections", value = "1" },
      { name = "log_duration", value = "1" },
      { name = "log_min_duration_statement", value = "1000" },
    ] : []
    content {
      name  = parameter.value.name
      value = parameter.value.value
    }
  }
}

# ─── RDS Instance ──────────────────────────────────────────────────────────────
resource "aws_db_instance" "main" {
  identifier = local.db_identifier

  engine         = var.db_engine
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  allocated_storage     = var.db_storage_gb
  max_allocated_storage = var.db_storage_gb * 5
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = replace(var.db_name, "-", "_")
  username = "dbadmin"
  password = random_password.db.result

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  parameter_group_name   = aws_db_parameter_group.main.name

  multi_az               = var.multi_az
  publicly_accessible    = false
  deletion_protection    = var.environment == "prod"
  skip_final_snapshot    = var.environment != "prod"
  final_snapshot_identifier = var.environment == "prod" ? "${local.db_identifier}-final-snapshot" : null

  backup_retention_period = var.backup_retention_days
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  performance_insights_enabled          = true
  performance_insights_retention_period = 7
  monitoring_interval                   = 60
  monitoring_role_arn                   = aws_iam_role.rds_monitoring.arn
  enabled_cloudwatch_logs_exports       = var.db_engine == "postgres" ? ["postgresql", "upgrade"] : ["error", "general", "slowquery"]

  tags = { Name = local.db_identifier }
}

# ─── Enhanced Monitoring Role ─────────────────────────────────────────────────
resource "aws_iam_role" "rds_monitoring" {
  name = "${local.db_identifier}-monitoring-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "monitoring.rds.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  role       = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}
