# ---------------------------------------------------------------------------
# Provider de AWS + resolucion de la red.
#
# El laboratorio reutiliza la VPC por defecto de la cuenta: el alumno no
# necesita crear VPC ni subredes, basta con tener una cuenta AWS con la VPC
# por defecto creada (la que crea el proveedor de la region al primer uso).
#
# Si la cuenta no tiene subred publica por defecto, se puede indicar una
# concreta con la variable `default_subnet_id`.
# ---------------------------------------------------------------------------

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
      Practice    = "P4.1"
      Course      = "DEAW-UD4"
    }
  }
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  default_subnet_ids = data.aws_subnets.default.ids

  # Subred efectiva donde se lanzan las instancias.
  selected_subnet_id = var.default_subnet_id != "" ? var.default_subnet_id : local.default_subnet_ids[0]

  # CIDR de la subred: se usa para construir la zona inversa y la ACL de
  # recursividad. Si el alumno fuerza una subred concreta, se usa la que se
  # indica en la variable `network_cidr`; si no, el de la subred real.
  network_cidr = var.network_cidr != "" ? var.network_cidr : data.aws_subnet.selected.cidr_block
}

data "aws_subnet" "selected" {
  id = local.selected_subnet_id
}
