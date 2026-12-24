terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
  backend "s3" {
    key          = "ecomflow/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
variable "region" { default = "eu-west-3" }
variable "admin_cidr" { type = string }
variable "public_key_path" { default = "~/.ssh/id_ed25519.pub" }
variable "instance_type" { default = "t3.xlarge" }
provider "aws" { region = var.region }
module "network" {
  source     = "./modules/network"
  admin_cidr = var.admin_cidr
}
module "vm" {
  source        = "./modules/vm"
  subnet_id     = module.network.subnet_id
  sg_id         = module.network.sg_id
  public_key    = file(pathexpand(var.public_key_path))
  instance_type = var.instance_type
}
output "public_ip" { value = module.vm.public_ip }
