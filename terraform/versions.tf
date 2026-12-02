# ---------------------------------------------------------------------------
# Versiones requeridas de Terraform y de los providers.
#
# El estado se guarda localmente (terraform/terraform.tfstate). Para uso en
# aula es suficiente; en produccion se usaria un backend remoto con bloqueo
# (ver Tema 1 -> intro-terraform.md, apartado "State").
# ---------------------------------------------------------------------------

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.4"
    }
  }
}
