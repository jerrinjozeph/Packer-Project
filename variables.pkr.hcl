variable "aws_region" {
  type = string
}
variable "project_name" {
  type = string
}
variable "project_env" {
  type = string
}
variable "instance_ami" {

  type = string
}
variable "instance_type" {

  type = string
}
locals {
  timestamp = "${formatdate("DD-MMM-YYYY-hh-mm",timestamp())}"
  image_name = "${var.project_name}-${var.project_env}-${local.timestamp}"
}
