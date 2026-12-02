# ---------------------------------------------------------------------------
# Las tres instancias del laboratorio:
#
#   dns    -> Debian 12 con BIND9 (el servidor DNS que hay que diagnosticar)
#   web    -> Amazon Linux 2023 con nginx (sirve la web de Ironman)
#   client -> Debian 12 (cliente desde el que el alumno hace las consultas)
#
# Las tres tienen IP publica para que el alumno pueda conectarse por SSH desde
# su workstation y para que el cliente (y su PC Windows) alcancen el servidor
# DNS en la IP privada de la VPC.
# ---------------------------------------------------------------------------

resource "aws_key_pair" "deploy" {
  key_name   = "${var.project_name}-${var.environment}"
  public_key = tls_private_key.deploy.public_key_openssh

  tags = {
    Name = "${var.project_name}-${var.environment}"
  }
}

module "dns" {
  source = "./modules/instances"

  name               = "${var.project_name}-${var.environment}-dns"
  ami_id             = data.aws_ami.debian.id
  instance_type      = var.instance_type
  subnet_id          = local.selected_subnet_id
  security_group_ids = [aws_security_group.dns.id]
  key_name           = aws_key_pair.deploy.key_name
  volume_size        = var.volume_size

  tags = {
    Role = "dns"
  }
}

module "web" {
  source = "./modules/instances"

  name               = "${var.project_name}-${var.environment}-web"
  ami_id             = data.aws_ami.amazon_linux.id
  instance_type      = var.instance_type
  subnet_id          = local.selected_subnet_id
  security_group_ids = [aws_security_group.web.id]
  key_name           = aws_key_pair.deploy.key_name
  volume_size        = var.volume_size

  tags = {
    Role = "web"
  }
}

module "client" {
  source = "./modules/instances"

  name               = "${var.project_name}-${var.environment}-client"
  ami_id             = data.aws_ami.debian.id
  instance_type      = var.instance_type
  subnet_id          = local.selected_subnet_id
  security_group_ids = [aws_security_group.client.id]
  key_name           = aws_key_pair.deploy.key_name
  volume_size        = var.volume_size

  tags = {
    Role = "client"
  }
}
