cat main.tf
resource "aws_security_group" "frontend" {
  name        = "${var.project_name}-${var.project_env}-frontend"
  description = "${var.project_name}-${var.project_env}-frontend"

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-${var.project_env}-frontend"
  }
}

resource "aws_instance" "frontend" {
  ami                    = data.aws_ami.app.image_id
  instance_type          = var.instance_type
  key_name               = "common_kp"
  vpc_security_group_ids = [aws_security_group.frontend.id]

  tags = {
    Name = "${var.project_name}-${var.project_env}-frontend"
  }

  lifecycle {

    create_before_destroy = true
  }
}

resource "aws_eip" "lb" {
  instance = aws_instance.frontend.id
  domain   = "vpc"
  tags = {
    Name = "${var.project_name}-${var.project_env}-eip"
  }
}

resource "aws_route53_record" "app" {
  zone_id = data.aws_route53_zone.selected.zone_id
  name    = "${var.hostname}.${var.domain_name}"
  type    = "A"
  ttl     = 300
  records = [aws_eip.lb.public_ip]
}
