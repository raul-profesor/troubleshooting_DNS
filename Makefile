# ===========================================================================
# Laboratorio de Troubleshooting DNS (Practica 4.1 - UD4)
#
# Terraform crea la infraestructura (3 EC2 + security groups + claves).
# Ansible configura el software (BIND9, nginx, web de Ironman) e introduce
# los errores sorteados en el despliegue.
#
# Uso habitual:
#   make deploy     # sortea 3 errores, crea todo y lo deja roto
#   make destroy    # destruye la infraestructura
#   make check      # valida sintaxis sin tocar AWS
#
# Para forzar una combinacion concreta de errores:
#   make deploy ERRORS=3,4,5
# ===========================================================================

SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := help

TF_DIR      := terraform
ANSIBLE_DIR := ansible
INVENTORY   := $(ANSIBLE_DIR)/inventory/hosts.ini
PLAYBOOK    := $(ANSIBLE_DIR)/playbooks/deploy.yml
TFVARS      := $(TF_DIR)/environments/dns-lab.tfvars
SCRIPT      := ./scripts/select_errors.sh
SCRIPT_DIR  := scripts

# Log del ultimo despliegue de Ansible. 'configure' NO muestra el output
# del despliegue (el alumno no debe ver nada); se guarda aqui para poder
# consultarlo con 'make output'.
ANSIBLE_LOG := .ansible-deploy.log

# Log del ultimo despliegue de Terraform. Su salida tampoco se muestra.
TF_LOG := .terraform-deploy.log

# --- Colores ---------------------------------------------------------------
BLUE  := \033[0;34m
GREEN := \033[0;32m
YELLOW:= \033[0;33m
RED   := \033[0;31m
NC    := \033[0m

# --- Sorteo de errores -----------------------------------------------------
# ERRORS=... fuerza una combinacion. Si no, se sortea una valida.
# La combinacion sorteada se guarda en .dns_errors para que apply y
# configure usen SIEMPRE la misma.
ERR_FILE := .dns_errors

.PHONY: help
help: ## Muestra esta ayuda
	@printf '%b\n' ""
	@printf '%b\n' "$(BLUE)══════════════════════════════════════════════════════════════$(NC)"
	@printf '%b\n' "$(BLUE)  Laboratorio de Troubleshooting DNS - Practica 4.1 (UD4)$(NC)"
	@printf '%b\n' "$(BLUE)══════════════════════════════════════════════════════════════$(NC)"
	@printf '%b\n' ""
	@printf '%b\n' "$(GREEN)Objetivos$(NC)"
	@printf '%b\n' "  $(GREEN)deploy$(NC)      Despliega el laboratorio completo (apply + configure)"
	@printf '%b\n' "  $(GREEN)apply$(NC)       Solo crea la infraestructura con Terraform"
	@printf '%b\n' "  $(GREEN)configure$(NC)   Solo configura el software del laboratorio"
	@printf '%b\n' "  $(GREEN)output$(NC)      Muestra las IPs y el dominio del laboratorio"
	@printf '%b\n' "  $(GREEN)solution$(NC)    Muestra los errores inyectados (uso del profesor)"
	@printf '%b\n' "  $(GREEN)destroy$(NC)     Destruye la infraestructura (y los costes)"
	@printf '%b\n' "  $(GREEN)clean$(NC)       Borra los ficheros locales generados"
	@printf '%b\n' "  $(GREEN)clean-force$(NC) Borra los ficheros locales aunque haya estado (puede dejar recursos huerfanos)"
	@printf '%b\n' "  $(GREEN)check$(NC)       Valida la sintaxis de Terraform y Ansible (sin AWS)"
	@printf '%b\n' ""
	@printf '%b\n' "$(YELLOW)Variables$(NC)"
	@printf '%b\n' "  ERRORS=$(BLUE)<combinacion>$(NC) Fuerza una combinacion concreta (uso del profesor; por defecto se sortea)"
	@printf '%b\n' ""
	@printf '%b\n' "$(GREEN)Ejemplos$(NC)"
	@printf '%b\n' "  make deploy"
	@printf '%b\n' "  make deploy ERRORS=<combinacion>   (uso del profesor)"
	@printf '%b\n' "  make destroy"
	@printf '%b\n' ""

# ===========================================================================
# Seleccion de errores
# ===========================================================================
# El profesor necesita saber QUE se inyecto en el despliegue actual (para
# corregir el ejercicio), pero esa informacion NO debe salir durante 'make
# deploy' ni en 'make output': el alumno podria verla y sabria que corregir.
# Por eso vive en un target aparte, que solo ejecuta el profesor.
.PHONY: solution
solution: ## Muestra los errores inyectados en el despliegue (uso del profesor)
	@if [ -f $(ERR_FILE) ]; then \
		printf '%b\n' "$(BLUE)Errores inyectados en este despliegue: $(GREEN)$$(cat $(ERR_FILE))$(NC)"; \
	else \
		printf '%b\n' "$(YELLOW)No hay ningun despliegue registrado.$(NC)"; \
	fi

# La combinacion se sortea UNA vez y se guarda, para que apply y configure
# apliquen siempre los mismos errores. Si .dns_errors ya existe, se reutiliza;
# 'make clean' la reinicia. No usar '#' dentro del script: Make une las
# lineas con '\' y el comentario se comeria el else/fi.
define SELECT_ERRORS
	@if [ -n "$(ERRORS)" ]; then \
		$(SCRIPT) "$(ERRORS)" > $(ERR_FILE).tmp || { \
			rm -f $(ERR_FILE).tmp; \
			echo "$(RED)ERROR: los parametros del despliegue no son validos.$(NC)"; \
			exit 1; }; \
		mv $(ERR_FILE).tmp $(ERR_FILE); \
	elif [ -f $(ERR_FILE) ]; then \
		:; \
	else \
		$(SCRIPT) > $(ERR_FILE).tmp && mv $(ERR_FILE).tmp $(ERR_FILE); \
	fi; \
	printf '%b\n' "$(BLUE)Preparando el escenario del laboratorio...$(NC)"
endef

# ===========================================================================
# Despliegue
# ===========================================================================
.PHONY: deploy
deploy: apply configure ## Despliegue completo del laboratorio
	@printf '%b\n' ""
	@printf '%b\n' "$(GREEN)✓ Laboratorio desplegado.$(NC)"
	@# No se muestran las IPs ni el dominio: esa informacion solo se consulta
	@# de forma explicita con 'make output'.

# Si el escenario 7 esta activo, el SG del DNS se crea SIN las reglas de
# ingress para el puerto 53 (lo controla Terraform con esta variable).
.PHONY: apply
apply: ## Crea la infraestructura con Terraform (3 EC2, SG, claves)
	@$(SELECT_ERRORS)
	@printf '%b\n' "$(BLUE)[1/2] Terraform: creando la infraestructura...$(NC)"
	@if grep -qw 7 $(ERR_FILE); then \
		export TF_VAR_dns_sg_udp53_enabled=false; \
	else \
		export TF_VAR_dns_sg_udp53_enabled=true; \
	fi; \
	export TF_VAR_dns_errors=$$(cat $(ERR_FILE)); \
	terraform -chdir=$(TF_DIR) init -input=false > $(TF_LOG) 2>&1 && \
	terraform -chdir=$(TF_DIR) apply -var-file="$(abspath $(TFVARS))" -input=false -auto-approve >> $(TF_LOG) 2>&1 || { \
		rc=$$?; \
		echo "$(RED)ERROR: la creacion de la infraestructura ha fallado ($$rc).$(NC)"; \
		tail -n 30 $(TF_LOG); \
		echo "$(RED)Log completo: $(TF_LOG)$(NC)"; \
		exit $$rc; }
	@chmod 600 $(TF_DIR)/.ssh/*.pem 2>/dev/null || true

.PHONY: configure
configure: ## Instala y configura el software del laboratorio
	@if [ -n "$(ERRORS)" ]; then \
		$(SCRIPT) "$(ERRORS)" > $(ERR_FILE).tmp || { \
			rm -f $(ERR_FILE).tmp; \
			echo "$(RED)ERROR: los parametros del despliegue no son validos.$(NC)"; \
			exit 1; }; \
		mv $(ERR_FILE).tmp $(ERR_FILE); \
		$(MAKE) --no-print-directory sync-inventory-errors; \
		printf '%b\n' "$(BLUE)Preparando el escenario del laboratorio...$(NC)"; \
	elif [ ! -f $(ERR_FILE) ]; then \
		$(SCRIPT) > $(ERR_FILE).tmp && mv $(ERR_FILE).tmp $(ERR_FILE); \
		printf '%b\n' "$(BLUE)Preparando el escenario del laboratorio...$(NC)"; \
	fi
	@printf '%b\n' "$(BLUE)[2/2] Ansible: instalando y configurando BIND9, nginx y la web...$(NC)"
	@test -f $(INVENTORY) || { \
		echo "$(RED)ERROR: no existe $(INVENTORY). Ejecuta 'make apply' primero.$(NC)"; \
		exit 1; }
	@# El output del despliegue NO se muestra: se guarda en $(ANSIBLE_LOG) para
	@# poder consultarlo con 'make output'. Si el despliegue falla, se muestra
	@# solo el error y el final del log, que es lo que hace falta para
	@# diagnosticar; el log completo sigue en $(ANSIBLE_LOG).
	@ANSIBLE_HOST_KEY_CHECKING=False ANSIBLE_ROLES_PATH=$(ANSIBLE_DIR)/roles \
		ansible-playbook -i $(INVENTORY) $(PLAYBOOK) > $(ANSIBLE_LOG) 2>&1 || { \
		rc=$$?; \
		echo "$(RED)ERROR: el despliegue ha fallado ($$rc).$(NC)"; \
		tail -n 30 $(ANSIBLE_LOG); \
		echo "$(RED)Log completo: $(ANSIBLE_LOG)$(NC)"; \
		exit $$rc; }
	@printf '%b\n' "$(GREEN)Despliegue completado. Consulta el detalle con 'make output'.$(NC)"

# El inventario lo genera Terraform durante 'apply', con la combinacion de
# errores que habia en ese momento. Si despues se fuerza otra combinacion
# con 'make configure ERRORS=...', hay que reflejarla tambien en el
# inventario: es de ahi de donde Ansible lee la variable 'dns_errors'.
.PHONY: sync-inventory-errors
sync-inventory-errors: ## Actualiza dns_errors en el inventario con el valor de ERR_FILE
	@test -f $(INVENTORY) || exit 0; \
	if grep -q '^dns_errors=' $(INVENTORY); then \
		sed -i "s/^dns_errors=.*/dns_errors=$$(cat $(ERR_FILE))/" $(INVENTORY); \
	else \
		printf '%s\n' "dns_errors=$$(cat $(ERR_FILE))" >> $(INVENTORY); \
	fi

# Se filtran dns_errors y dns_sg_udp53_enabled del 'terraform output':
# revelarian que fallo se inyecto (dns_sg_udp53_enabled alude al puerto 53).
.PHONY: output
output: ## Muestra las IPs y el dominio del laboratorio
	@printf '%b\n' ""
	@printf '%b\n' "$(BLUE)══════════════════════════════════════════════════════════════$(NC)"
	@printf '%b\n' "  Laboratorio de Troubleshooting DNS"
	@printf '%b\n' "$(BLUE)══════════════════════════════════════════════════════════════$(NC)"
	@terraform -chdir=$(TF_DIR) output 2>/dev/null \
		| grep -vE '^(dns_errors|dns_sg_udp53_enabled)[[:space:]]*=' || true
	@DNS_IP="$$(terraform -chdir=$(TF_DIR) output -raw dns_private_ip 2>/dev/null || true)"; \
	WEB_IP="$$(terraform -chdir=$(TF_DIR) output -raw web_public_ip 2>/dev/null || true)"; \
	WEB_HOST="$$(terraform -chdir=$(TF_DIR) output -raw web_hostname 2>/dev/null || true)"; \
	if [ -n "$$DNS_IP" ]; then \
		printf '%b\n' ""; \
		printf '%b\n' "$(BLUE)El alumno debe consultar desde el cliente o desde su PC Windows:$(NC)"; \
		printf '%b\n' "  nslookup $${WEB_HOST:-www.campeones-ironman.daw} $$DNS_IP"; \
		printf '%b\n' ""; \
		printf '%b\n' "$(BLUE)La web (accesible por IP, no depende de DNS):$(NC)"; \
		printf '%b\n' "  http://$$WEB_IP/"; \
	fi
	@if [ -f $(ANSIBLE_LOG) ]; then \
		printf '%b\n' ""; \
		printf '%b\n' "$(BLUE)══════════════════════════════════════════════════════════════$(NC)"; \
		printf '%b\n' "  Log del ultimo despliegue (Ansible)"; \
		printf '%b\n' "$(BLUE)══════════════════════════════════════════════════════════════$(NC)"; \
		cat $(ANSIBLE_LOG); \
	fi
	@if [ -f $(TF_LOG) ]; then \
		printf '%b\n' ""; \
		printf '%b\n' "$(BLUE)══════════════════════════════════════════════════════════════$(NC)"; \
		printf '%b\n' "  Log del ultimo despliegue (Terraform)"; \
		printf '%b\n' "$(BLUE)══════════════════════════════════════════════════════════════$(NC)"; \
		cat $(TF_LOG); \
	fi

# ===========================================================================
# Limpieza
# ===========================================================================
.PHONY: destroy
destroy: ## Destruye la infraestructura del laboratorio
	@printf '%b\n' "$(RED)Destruyendo la infraestructura...$(NC)"
	@terraform -chdir=$(TF_DIR) init -input=false > $(TF_LOG) 2>&1
	@terraform -chdir=$(TF_DIR) destroy -var-file="$(abspath $(TFVARS))" -auto-approve >> $(TF_LOG) 2>&1
	@# 'terraform destroy' NO borra el fichero de estado: lo deja vacio. Si se
	@# deja ahi, 'make clean' lo interpreta como "laboratorio aun desplegado" y
	@# aborta, obligando a 'make clean-force'. Se elimina aqui, que es el punto
	@# donde sabemos con certeza que ya no queda ningun recurso vivo.
	@rm -f $(TF_DIR)/terraform.tfstate $(TF_DIR)/terraform.tfstate.*
	@rm -f $(ERR_FILE) $(ANSIBLE_LOG) $(TF_LOG)
	@printf '%b\n' "$(GREEN)Infraestructura destruida.$(NC)"

.PHONY: clean
clean: ## Borra los ficheros locales generados (no toca AWS)
	@if bash $(SCRIPT_DIR)/state_has_resources.sh $(TF_DIR)/terraform.tfstate; then \
		printf '%s\n' "$(YELLOW)Hay estado de Terraform: el laboratorio puede seguir desplegado en AWS.$(NC)"; \
		printf '%b\n' "$(YELLOW)Si lo destruyes, borra el estado y los recursos quedan huerfanos (y cobrandose).$(NC)"; \
		printf '%b\n' "$(YELLOW)Ejecuta 'make destroy' primero, o 'make clean-force' si sabes lo que haces.$(NC)"; \
		exit 1; \
	fi
	rm -rf $(TF_DIR)/.terraform $(TF_DIR)/.ssh
	rm -f $(TF_DIR)/*.tfstate $(TF_DIR)/*.tfstate.* $(TF_DIR)/crash.log
	rm -f $(INVENTORY) $(ERR_FILE) $(ANSIBLE_LOG) $(TF_LOG)
	@printf '%b\n' "$(GREEN)Ficheros locales borrados.$(NC)"

.PHONY: clean-force
clean-force: ## Borra los ficheros locales aunque haya estado de Terraform (puede dejar recursos huerfanos en AWS)
	rm -rf $(TF_DIR)/.terraform $(TF_DIR)/.ssh
	rm -f $(TF_DIR)/*.tfstate $(TF_DIR)/*.tfstate.* $(TF_DIR)/crash.log
	rm -f $(INVENTORY) $(ERR_FILE) $(ANSIBLE_LOG) $(TF_LOG)
	@printf '%b\n' "$(RED)Ficheros locales borrados. Si el laboratorio estaba desplegado, sus recursos siguen en AWS: eliminalos con 'make destroy'.$(NC)"

# ===========================================================================
# Comprobaciones
# ===========================================================================
.PHONY: check
check: check-errors check-tf check-ansible ## Valida todo sin tocar AWS

.PHONY: check-errors
check-errors: ## Valida la tabla de combinaciones validas de errores
	@$(SCRIPT) --check

.PHONY: check-tf
check-tf: ## Valida la configuracion de Terraform
	@terraform -chdir=$(TF_DIR) fmt -check -recursive
	@terraform -chdir=$(TF_DIR) init -backend=false -input=false >/dev/null
	@terraform -chdir=$(TF_DIR) validate

.PHONY: check-ansible
check-ansible: ## Valida la sintaxis de los playbooks de Ansible
	@ANSIBLE_HOST_KEY_CHECKING=False ANSIBLE_ROLES_PATH=$(ANSIBLE_DIR)/roles \
		ansible-playbook --syntax-check -i $(ANSIBLE_DIR)/inventory/hosts.ini.example $(PLAYBOOK)

# ===========================================================================
# Tests de los errores inyectados (requiere Docker)
# ===========================================================================
.PHONY: test
test: ## Verifica los 7 errores contra un BIND9 real (necesita Docker)
	@bash $(TESTS_DIR)/run_tests.sh

TESTS_DIR := tests
