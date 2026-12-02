# ---------------------------------------------------------------------------
# Laboratorio de Troubleshooting DNS - entorno de aula
#
# Infraestructura:
#   - dns    : Debian 12 con BIND9
#   - web    : Amazon Linux 2023 con nginx (sirve la web de Ironman)
#   - client : Debian 12 (cliente de consultas DNS)
#
# El dominio de trabajo es campeones-ironman.daw, igual que en la practica 4.1, para que el
# alumno transfiera lo que ya aprendio.
#
# Uso:
#   terraform init
#   terraform apply -var-file=environments/dns-lab.tfvars
# ---------------------------------------------------------------------------

aws_region   = "us-east-1"
project_name = "dns-lab"
environment  = "ud4"

instance_type = "t3.small"
volume_size   = 20

# Dominio
domain_name  = "campeones-ironman.daw"
web_hostname = "www.campeones-ironman.daw"

# La red privada se deduce de la subred seleccionada por Terraform.
# Si el aula tiene una VPC con un CIDR concreto, se puede fijar aqui:
# network_cidr = "10.0.0.0/16"

# --- Errores a introducir ---------------------------------------------------
# NO se fija aqui: el Makefile sortea una combinacion valida de 3 errores en
# cada despliegue y la pasa a Terraform con la variable de entorno
# TF_VAR_dns_errors. Si se fijase aqui, el valor de esta variable (-var-file)
# tiene prioridad sobre TF_VAR_ y el sorteo no tendria efecto.
#
# Para forzar una combinacion concreta:
#
#   make deploy ERRORS=3,4,5
#
# Las combinaciones validas son: 1,7,8 | 3,4,5 | 3,4,8 | 3,5,8 | 4,5,8

# El security group del DNS incluye UDP/TCP 53 mientras el escenario 7 no
# este entre los errores. El Makefile lo ajusta automaticamente con
# TF_VAR_dns_sg_udp53_enabled.

tags = {
  Scenario    = "dns-troubleshooting"
  Description = "Laboratorio de troubleshooting DNS - UD4"
}
