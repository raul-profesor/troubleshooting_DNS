# ---------------------------------------------------------------------------
# Modulo reutilizable de instancias EC2.
#
# Se factoriza aparte (como en automatizacion.P3.4) para que la logica de
# crear una instancia con su par de claves, su SG y sus tags viva en un
# unico sitio.
# ---------------------------------------------------------------------------

resource "aws_instance" "this" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = var.security_group_ids
  key_name                    = var.key_name
  associate_public_ip_address = true

  ebs_block_device {
    device_name = "/dev/sda1"
    volume_size = var.volume_size
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tags = merge(
    {
      Name = var.name
    },
    var.tags,
  )
}
