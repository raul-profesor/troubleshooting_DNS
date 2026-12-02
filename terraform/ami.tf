# ---------------------------------------------------------------------------
# AMIs
#
# Se buscan por nombre y se toma la mas reciente de la region, de forma que
# el despliegue no dependa de un identificador de AMI concreto que caduca.
#
#   - Debian 12 (bookworm): servidor DNS (BIND9)
#   - Amazon Linux 2023:  servidor web (nginx)
#   - Debian 12 (bookworm): cliente de consultas DNS
#
# Para Amazon Linux se usa el owner oficial de Amazon (137112412989) y se
# busca por el nombre del marketplace, que es estable.
# ---------------------------------------------------------------------------

data "aws_ami" "debian" {
  most_recent = true
  owners      = ["136693071363"] # Debian

  filter {
    name   = "name"
    values = ["debian-12-amd64-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["137112412989"] # Amazon Linux

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-6.1-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}
