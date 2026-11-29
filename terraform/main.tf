terraform {
  required_providers {
    aws={
        source = "hashicorp/aws"
        version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# --- variables ---

variable "aws_region" {
    description = "AWS region for the lab"
    type        = string
    default = "us-west-2"
}

#variable "key_name"{
#    description = ""
#    type    =   string
#}

variable "my_ip_cidr" {
    description = "Your Public IP in CIDR notation"
    type = string
}

variable "instances" {
    description = "Map of EC2 instances to provision"
    type        = map(object({
        name = string
        role = string        
    }))
    default = {
      "web" = {
        name = "prod-web"
        role = "web"

      }
      "db" ={
        name = "prod-db"
        role = "db"
      }
    }
}

# --- Data Sources --- 

data "aws_vpc" "default"{
    default = true
}

data "aws_ami" "ubuntu"{
    most_recent = true
    owners = ["099720109477"] # Canonical

    filter {
      name = "name"
      values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
    }
}

# --- Networking & Security ---

resource "aws_security_group" "lab_sg" {
  name = "tf-ansible-lab-sg"
  description = "Allow SSH from admin IP and HTTP from anywhere"
  vpc_id = data.aws_vpc.default.id

    tags = {
      Name  = "tf-ansible-lab-sg"
      Environment = "prod"  
    }
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
    security_group_id = aws_security_group.lab_sg.id
    description = "SSH from Admin IP"
    cidr_ipv4 = var.my_ip_cidr
    from_port = 22
    to_port = 22
    ip_protocol = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "http" {
    security_group_id = aws_security_group.lab_sg.id
    description = "HTTP from anywhere"
    cidr_ipv4 = "0.0.0.0/0"
    from_port = 80
    to_port = 80
    ip_protocol = "tcp"
  
}

## Outbound access is required so Ansible can run apt update/install in Milestone 2

resource "aws_vpc_security_group_egress_rule" "allow_outbound" {
    security_group_id = aws_security_group.lab_sg.id
    description = "Allow outbound traffic"
    cidr_ipv4 = "0.0.0.0/0"
    ip_protocol = "-1"
}

# --- Key Management ---

resource "aws_key_pair" "lab_key" {
    key_name = "tf-ansible-lab-key"
    public_key = file("../keys/lab_key.pub")
}

# --- EC2 Instance (for each) ---

resource "aws_instance" "servers" {
    for_each = var.instances
    
    ami = data.aws_ami.ubuntu.id
    instance_type = "t3.micro"
    key_name = aws_key_pair.lab_key.key_name
    vpc_security_group_ids = [aws_security_group.lab_sg.id]
    associate_public_ip_address = true

    tags = {
        Name = "${each.value.name}"
        Environment = "prod"
        Role = each.value.role
    }
}