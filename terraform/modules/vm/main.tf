variable "subnet_id" { type = string }
variable "sg_id" { type = string }
variable "public_key" { type = string }
variable "instance_type" { type = string }
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}
resource "aws_key_pair" "this" {
  key_name   = "ecomflow"
  public_key = var.public_key
}
resource "aws_instance" "node" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.sg_id]
  key_name               = aws_key_pair.this.key_name
  root_block_device {
    volume_size = 40
    encrypted   = true
  }
  metadata_options { http_tokens = "required" }
  tags = { Name = "ecomflow-k3s" }
}
output "public_ip" { value = aws_instance.node.public_ip }
