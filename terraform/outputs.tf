output "public_alb_dns" {
  value = aws_lb.public.dns_name
}

output "internal_alb_dns" {
  value = aws_lb.internal.dns_name
}

output "rds_primary_endpoint" {
  value = aws_db_instance.primary.endpoint
}

output "rds_replica_endpoint" {
  value = aws_db_instance.replica.endpoint
}

output "web_ec2_public_ips" {
  value = aws_instance.web[*].public_ip
}

output "app_ec2_private_ips" {
  value = aws_instance.app[*].private_ip
}

output "vpc_id" {
  value = aws_vpc.main.id
}
