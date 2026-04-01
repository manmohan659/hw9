resource "aws_instance" "monitoring" {
  ami                    = var.custom_ami_id
  instance_type          = var.instance_type
  key_name               = var.key_name
  subnet_id              = var.private_subnet_id
  vpc_security_group_ids = [var.monitoring_sg_id]

  user_data = base64encode(templatefile("${path.module}/user_data.sh.tpl", {
    private_instance_ips = var.private_instance_ips
  }))

  tags = {
    Name = "devops-monitoring-server"
  }
}
