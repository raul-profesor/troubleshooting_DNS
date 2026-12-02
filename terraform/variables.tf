# ---------------------------------------------------------------------------
# Variables del laboratorio de troubleshooting DNS.
# ---------------------------------------------------------------------------

variable "aws_region" {
  description = "Region de AWS donde se despliega"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefijo de los recursos (nombres de SG, claves, tags)"
  type        = string
  default     = "dns-lab"
}

variable "environment" {
  description = "Nombre del entorno (se usa en los nombres de los recursos)"
  type        = string
  default     = "ud4"
}

variable "instance_type" {
  description = "Tipo de instancia EC2"
  type        = string
  default     = "t3.small"
}

variable "volume_size" {
  description = "Tamano del volumen raiz en GiB"
  type        = number
  default     = 20
}

variable "default_subnet_id" {
  description = <<-EOT
    Subred donde se lanzan las instancias.
    Si se deja vacio, se usa la primera subred de la VPC por defecto.
  EOT
  type        = string
  default     = ""
}

variable "network_cidr" {
  description = <<-EOT
    CIDR de la red privada del laboratorio. Se usa para construir la zona
    inversa (in-addr.arpa) y la ACL de recursividad de BIND9.
    Si se deja vacio, se deduce de la subred seleccionada.
  EOT
  type        = string
  default     = ""
}

# ---------------------------------------------------------------------------
# Dominio
# ---------------------------------------------------------------------------

variable "domain_name" {
  description = "Dominio de trabajo del laboratorio"
  type        = string
  default     = "deaw.es"
}

variable "web_hostname" {
  description = "Nombre completo (FQDN) del servidor web dentro del dominio"
  type        = string
  default     = "juicy.deaw.es"
}

# ---------------------------------------------------------------------------
# Seleccion de errores
# ---------------------------------------------------------------------------

variable "dns_errors" {
  description = <<-EOT
    Lista de errores a introducir, separados por coma (p. ej. "3,4,5").
    Valores permitidos: 1, 2, 3, 4, 5, 7, 8.

    Si se deja vacia, el Makefile sortea una combinacion valida de 3 errores
    (ver docs/superpowers/specs/2026-11-28-dns-troubleshooting-lab-design.md,
    apartado 6.2). El escenario 2 es incompatible con cualquier otro error,
    porque enmascara al resto: solo puede desplegarse en solitario.
  EOT
  type        = string
  default     = ""

  validation {
    condition = var.dns_errors == "" || can(regex(
      "^\\s*(1|2|3|4|5|7|8)\\s*(,\\s*(1|2|3|4|5|7|8)\\s*)*$",
      var.dns_errors
    ))
    error_message = <<-EOT
      dns_errors debe ser una lista de numeros de escenario separados por coma.
      Valores permitidos: 1, 2, 3, 4, 5, 7, 8. Ejemplo: "3,4,5".
    EOT
  }
}

variable "dns_sg_udp53_enabled" {
  description = <<-EOT
    Si es true, el security group del servidor DNS incluye las reglas de
    ingress para DNS (UDP 53 y TCP 53) desde la red privada.

    El escenario 7 (el servidor funciona en local pero no desde el cliente)
    consiste precisamente en que estas reglas NO existen. El Makefile lo
    controla automaticamente segun la terna sorteada.
  EOT
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags adicionales para las instancias"
  type        = map(string)
  default     = {}
}
