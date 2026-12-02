# ---------------------------------------------------------------------------
# Variables del modulo de instancias.
# ---------------------------------------------------------------------------

variable "name" {
  description = "Nombre de la instancia (tag Name)"
  type        = string
}

variable "ami_id" {
  description = "AMI con la que se lanza la instancia"
  type        = string
}

variable "instance_type" {
  description = "Tipo de instancia EC2"
  type        = string
  default     = "t3.small"
}

variable "subnet_id" {
  description = "Subred donde se lanza la instancia"
  type        = string
}

variable "security_group_ids" {
  description = "Security groups asociados"
  type        = list(string)
}

variable "key_name" {
  description = "Nombre del par de claves EC2"
  type        = string
}

variable "volume_size" {
  description = "Tamano del volumen raiz en GiB"
  type        = number
  default     = 20
}

variable "tags" {
  description = "Tags adicionales"
  type        = map(string)
  default     = {}
}
