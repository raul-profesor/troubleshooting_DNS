# ---------------------------------------------------------------------------
# Zona inversa
#
# `in-addr.arpa` es la zona inversa de un IPv4. La direccion se lee de
# derecha a izquierda: la IP 10.0.0.20 se consulta como
# 20.0.0.10.in-addr.arpa.
#
# Para que esa consulta caiga dentro de una zona autoritativa, la zona debe
# ser un SUFIJO de ese nombre. Para la red 10.0.0.0/16 las opciones validas
# son:
#
#   zona 10.in-addr.arpa      -> etiqueta del host: 0.0.20
#   zona 0.10.in-addr.arpa    -> etiqueta del host: 0.20
#   zona 0.0.10.in-addr.arpa  -> etiqueta del host: 20
#
# Se usa la primera: zona "10.in-addr.arpa" y etiqueta "0.0.20".
#
# IMPORTANTE: la zona y la etiqueta deben ser COHERENTES entre si. Si no,
# la resolucion inversa no devuelve nada aunque `named-checkzone` diga OK.
# Es el error clasico de la practica 4.1.
# ---------------------------------------------------------------------------

locals {
  octets = split(".", local.network_cidr)

  # Prefijo de la zona inversa: los dos primeros octetos del CIDR, invertidos.
  #   10.0.0.0/16  ->  "10.in-addr.arpa"
  reverse_zone_prefix = join(".", reverse(slice(local.octets, 0, 2)))

  # Zona inversa completa.
  reverse_zone = "${local.reverse_zone_prefix}.in-addr.arpa"
}

# ---------------------------------------------------------------------------
# Outputs
#
# Los outputs que contienen datos del laboratorio (IPs, dominio, identificadores)
# son "sensitive": terraform los sustituye por "<sensitive>" al mostrarlos, de
# modo que el bloque "Outputs:" que imprime "terraform apply" NO revela nada.
#
# El valor real sigue disponible con "terraform output -raw <nombre>", que es
# lo que usa "make output".
# ---------------------------------------------------------------------------

output "dns_private_ip" {
  description = "IP privada del servidor DNS"
  value       = module.dns.private_ip
  sensitive   = true
}

output "dns_public_ip" {
  description = "IP publica del servidor DNS"
  value       = module.dns.public_ip
  sensitive   = true
}

output "web_private_ip" {
  description = "IP privada del servidor web"
  value       = module.web.private_ip
  sensitive   = true
}

output "web_public_ip" {
  description = "IP publica del servidor web"
  value       = module.web.public_ip
  sensitive   = true
}

output "client_private_ip" {
  description = "IP privada del cliente"
  value       = module.client.private_ip
  sensitive   = true
}

output "client_public_ip" {
  description = "IP publica del cliente"
  value       = module.client.public_ip
  sensitive   = true
}

output "domain_name" {
  description = "Dominio de trabajo"
  value       = var.domain_name
  sensitive   = true
}

output "web_hostname" {
  description = "FQDN del servidor web"
  value       = var.web_hostname
  sensitive   = true
}

output "network_cidr" {
  description = "CIDR de la red privada del laboratorio"
  value       = local.network_cidr
  sensitive   = true
}

output "reverse_zone" {
  description = "Zona inversa (in-addr.arpa) de la red privada"
  value       = local.reverse_zone
  sensitive   = true
}

output "reverse_zone_prefix" {
  description = "Prefijo de la zona inversa (p. ej. 10 para 10.in-addr.arpa)"
  value       = local.reverse_zone_prefix
  sensitive   = true
}

output "dns_sg_id" {
  description = "ID del security group del servidor DNS"
  value       = aws_security_group.dns.id
  sensitive   = true
}

output "dns_sg_udp53_enabled" {
  description = "Si el security group del servidor DNS incluye las reglas DNS (53 UDP/TCP)"
  value       = var.dns_sg_udp53_enabled
}

output "dns_errors" {
  description = "Errores de DNS introducidos en este despliegue"
  value       = var.dns_errors
}

output "site_url" {
  description = "URL publica de la web (acceso por IP, sin depender de DNS)"
  value       = "http://${module.web.public_ip}/"
  sensitive   = true
}

output "private_key_path" {
  description = "Ruta de la clave privada SSH generada"
  value       = local_file.deploy_private_key.filename
}

output "ansible_inventory_path" {
  description = "Ruta del inventario de Ansible generado"
  value       = local_file.ansible_inventory.filename
}

# ---------------------------------------------------------------------------
# Inventario de Ansible generado por Terraform
#
# Este fichero se escribe en disco y es el que usa el playbook. Es la union
# "Terraform crea la infraestructura -> Terraform genera el inventario ->
# Ansible configura el software e introduce los errores".
# ---------------------------------------------------------------------------

resource "local_file" "ansible_inventory" {
  filename             = "${path.module}/../ansible/inventory/hosts.ini"
  content              = local.ansible_inventory_content
  file_permission      = "0600"
  directory_permission = "0755"
}

locals {
  ansible_inventory_content = <<-EOT
    # ==========================================================
    # Inventario generado automaticamente por Terraform
    # Laboratorio de troubleshooting DNS - entorno ${var.environment}
    # NO EDITAR A MANO: se regenera en cada `terraform apply`.
    # ==========================================================

    [all:vars]
    project_name=${var.project_name}
    lab_environment=${var.environment}

    # --- Dominio ---
    domain_name=${var.domain_name}
    web_hostname=${var.web_hostname}

    # --- Red ---
    network_cidr=${local.network_cidr}
    reverse_zone=${local.reverse_zone}
    reverse_zone_prefix=${local.reverse_zone_prefix}
    client_subnet=${local.network_cidr}

    # --- Direcciones ---
    dns_private_ip=${module.dns.private_ip}
    dns_public_ip=${module.dns.public_ip}
    web_private_ip=${module.web.private_ip}
    web_public_ip=${module.web.public_ip}
    client_private_ip=${module.client.private_ip}
    client_public_ip=${module.client.public_ip}

    # --- Security group del servidor DNS ---
    dns_sg_id=${aws_security_group.dns.id}
    dns_sg_udp53_enabled=${var.dns_sg_udp53_enabled}

    # --- Parametros del escenario ---
    dns_errors=${var.dns_errors}

    ansible_ssh_private_key_file=${abspath(local_file.deploy_private_key.filename)}
    ansible_python_interpreter=/usr/bin/python3

    [dns]
    ${module.dns.public_ip} ansible_host=${module.dns.public_ip} ansible_user=admin

    [web]
    ${module.web.public_ip} ansible_host=${module.web.public_ip} ansible_user=ec2-user

    [client]
    ${module.client.public_ip} ansible_host=${module.client.public_ip} ansible_user=admin
  EOT
}
