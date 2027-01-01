data "aws_ami" "app" {
  most_recent = true
  name_regex  = "${var.project_name}-${var.project_env}*"
  owners      = ["self"]

  filter {
    name   = "tag:Project"
    values = [var.project_name]
  }

  filter {
    name   = "tag:Environment"
    values = [var.project_env]
  }
}

data "aws_route53_zone" "selected" {
  name         = var.domain_name
  private_zone = false
}
