output "app_instance_id" {
  description = "App EC2 instance ID."
  value       = aws_instance.app.id
}

output "app_public_ip" {
  description = "App EC2 ephemeral public IPv4."
  value       = aws_instance.app.public_ip
}

output "app_private_ip" {
  description = "App EC2 private IPv4."
  value       = aws_instance.app.private_ip
}

output "db_instance_id" {
  description = "DB EC2 instance ID, or null in single-EC2 mode."
  value       = one(aws_instance.db[*].id)
}

output "db_private_ip" {
  description = "DB EC2 private IPv4, or null in single-EC2 mode."
  value       = one(aws_instance.db[*].private_ip)
}

output "db_bearing_instance_id" {
  description = "Instance that hosts the database (DB EC2, or App EC2 in single-EC2 mode)."
  value       = var.enable_private_db_ec2 ? aws_instance.db[0].id : aws_instance.app.id
}

output "db_bearing_instance_az" {
  description = "AZ of the database-bearing instance (EBS data volume must match)."
  value       = var.enable_private_db_ec2 ? aws_instance.db[0].availability_zone : aws_instance.app.availability_zone
}
