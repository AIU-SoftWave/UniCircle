output "vpc_id" {
  description = "VPC ID."
  value       = aws_vpc.this.id
}

output "public_subnet_id" {
  description = "Public subnet ID."
  value       = aws_subnet.public.id
}

output "private_subnet_id" {
  description = "Private subnet ID."
  value       = aws_subnet.private.id
}

output "public_route_table_id" {
  description = "rtb-public ID."
  value       = aws_route_table.public.id
}

output "private_route_table_id" {
  description = "rtb-private ID."
  value       = aws_route_table.private.id
}

output "vpce_s3_id" {
  description = "S3 Gateway VPC Endpoint ID, or null when disabled."
  value       = one(aws_vpc_endpoint.s3[*].id)
}

output "s3_prefix_list_id" {
  description = "AWS-managed S3 prefix list ID."
  value       = data.aws_ec2_managed_prefix_list.s3.id
}

output "sg_app_id" {
  description = "unicircle-sg-app ID."
  value       = aws_security_group.app.id
}

output "sg_db_id" {
  description = "unicircle-sg-db ID."
  value       = aws_security_group.db.id
}
