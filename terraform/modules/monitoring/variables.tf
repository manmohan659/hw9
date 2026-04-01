variable "instance_type" {
  description = "Instance type for monitoring server"
  type        = string
}

variable "custom_ami_id" {
  description = "Custom AMI ID from Packer (has Docker + node_exporter)"
  type        = string
}

variable "key_name" {
  description = "SSH key pair name"
  type        = string
}

variable "private_subnet_id" {
  description = "Private subnet ID for the monitoring instance"
  type        = string
}

variable "monitoring_sg_id" {
  description = "Security group ID for monitoring instance"
  type        = string
}

variable "private_instance_ips" {
  description = "List of private instance IPs to monitor"
  type        = list(string)
}
