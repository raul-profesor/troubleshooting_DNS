# ---------------------------------------------------------------------------
# Security groups del laboratorio de troubleshooting DNS
#
#   dns-sg    -> SSH (22) + DNS (53 UDP y TCP) desde la red privada
#   web-sg    -> SSH (22) + HTTP (80) desde cualquier origen
#   client-sg -> SSH (22) desde cualquier origen
#
# NOTA SOBRE EL ESCENARIO 7 (el servidor funciona en local pero no desde el
# cliente): el error se inyecta en la REGLA DE INGRESO de UDP 53 del SG del
# servidor DNS. Cuando la terna de errores incluye el 7, Terraform crea el SG
# SIN esa regla. El alumno debe diagnosticarlo (mirando las reglas del SG) y
# corregirlo con AWS CLI. La regla correcta NO esta en una plantilla
# versionada: se documenta en la guia de resolucion como comando a ejecutar.
#
# `dns_sg_udp53_enabled` se lee del entorno (TF_VAR_dns_sg_udp53_enabled) para
# que el Makefile pueda controlarlo segun la terna de errores sorteada.
# ---------------------------------------------------------------------------

resource "aws_security_group" "dns" {
  name        = "${var.project_name}-${var.environment}-dns-sg"
  description = "Servidor DNS BIND9 - laboratorio de troubleshooting (${var.environment})"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH desde cualquier origen (administracion)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Salida a Internet (apt, DNS raiz, recursividad)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-dns-sg"
  }
}

# Regla de DNS: solo se crea si `dns_sg_udp53_enabled` es true.
# El escenario 7 consiste precisamente en que esta regla NO exista.
resource "aws_security_group_rule" "dns_udp53" {
  count = var.dns_sg_udp53_enabled ? 1 : 0

  type              = "ingress"
  description       = "Consultas DNS (UDP 53) desde la red privada ${local.network_cidr}"
  from_port         = 53
  to_port           = 53
  protocol          = "udp"
  security_group_id = aws_security_group.dns.id
  cidr_blocks       = [local.network_cidr]
}

# DNS sobre TCP: lo usan las respuestas truncadas y las transferencias de zona.
# Tambien se omite en el escenario 7, porque el sintoma del alumno es el mismo
# (el cliente no puede resolver nada).
resource "aws_security_group_rule" "dns_tcp53" {
  count = var.dns_sg_udp53_enabled ? 1 : 0

  type              = "ingress"
  description       = "Consultas DNS (TCP 53) desde la red privada ${local.network_cidr}"
  from_port         = 53
  to_port           = 53
  protocol          = "tcp"
  security_group_id = aws_security_group.dns.id
  cidr_blocks       = [local.network_cidr]
}

resource "aws_security_group" "web" {
  name        = "${var.project_name}-${var.environment}-web-sg"
  description = "Servidor web nginx - laboratorio de troubleshooting (${var.environment})"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH desde cualquier origen (administracion)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP desde cualquier origen (la web se prueba desde el navegador)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Salida a Internet (apt, dnf)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-web-sg"
  }
}

resource "aws_security_group" "client" {
  name        = "${var.project_name}-${var.environment}-client-sg"
  description = "Cliente de consultas DNS - laboratorio de troubleshooting (${var.environment})"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH desde cualquier origen (administracion y diagnostico)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Salida a Internet (apt, consultas DNS)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-client-sg"
  }
}
