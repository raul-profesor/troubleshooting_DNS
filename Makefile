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
	@printf '%b\n' "  $(GREEN)deploy$(NC)      Despliega completo: sortea los errores, apply + configure"
	@printf '%b\n' "  $(GREEN)apply$(NC)       Solo crea la infraestructura con Terraform"
	@printf '%b\n' "  $(GREEN)configure$(NC)   Solo configura el software e introduce los errores"
	@printf '%b\n' "  $(GREEN)output$(NC)      Muestra las IPs, el dominio y los errores introducidos"
	@printf '%b\n' "  $(GREEN)errors$(NC)      Muestra la combinacion de errores actual y las validas"
	@printf '%b\n' "  $(GREEN)destroy$(NC)     Destruye la infraestructura (y los costes)"
	@printf '%b\n' "  $(GREEN)clean$(NC)       Borra los ficheros locales generados"
	@printf '%b\n' "  $(GREEN)clean-force$(NC) Borra los ficheros locales aunque haya estado (puede dejar recursos huerfanos)"
	@printf '%b\n' "  $(GREEN)check$(NC)       Valida la sintaxis de Terraform y Ansible (sin AWS)"
	@printf '%b\n' ""
	@printf '%b\n' "$(YELLOW)Variables$(NC)"
	@printf '%b\n' "  ERRORS=$(BLUE)1,7,8$(NC)   Fuerza la combinacion de errores (por defecto: se sortea)"
	@printf '%b\n' ""
	@printf '%b\n' "$(GREEN)Ejemplos$(NC)"
	@printf '%b\n' "  make deploy"
	@printf '%b\n' "  make deploy ERRORS=3,4,5"
	@printf '%b\n' "  make destroy"
	@printf '%b\n' ""

# ===========================================================================
# Seleccion de errores
# ===========================================================================
.PHONY: errors
errors: ## Muestra la combinacion de errores actual y las validas
	@printf '%b\n' ""
	@printf '%b\n' "$(BLUE)Combinaciones validas de errores (3 escenarios sin enmascaramiento):$(NC)"
	@$(SCRIPT) --list | sed 's/^/  /'
	@printf '%b\n' ""
	@if [ -f $(ERR_FILE) ]; then \
		printf '%b\n' "$(BLUE)Combinacion de este despliegue: $(GREEN)$$(cat $(ERR_FILE))$(NC)"; \
	else \
		printf '%b\n' "$(YELLOW)Todavia no se ha sorteado ninguna combinacion para este despliegue.$(NC)"; \
	fi
	@printf '%b\n' ""

# La combinacion se sortea UNA vez y se guarda, para que apply y configure
# apliquen siempre los mismos errores. Si .dns_errors ya existe, se reutiliza;
# 'make clean' la reinicia. No usar '#' dentro del script: Make une las
# lineas con '\' y el comentario se comeria el else/fi.
define SELECT_ERRORS
	@if [ -n "$(ERRORS)" ]; then \
		$(SCRIPT) "$(ERRORS)" > $(ERR_FILE) || { \
			echo "$(RED)ERROR: combinacion de errores no valida.$(NC)"; \
			$(SCRIPT) --list; exit 1; }; \
	elif [ -f $(ERR_FILE) ]; then \
		:; \
	else \
		$(SCRIPT) > $(ERR_FILE); \
	fi; \
	printf '%b\n' "$(BLUE)Errores de este despliegue: $(GREEN)$$(cat $(ERR_FILE))$(NC)"; \
	printf '%b\n' "$(YELLOW)  (para ver el detalle: make output)$(NC)"
endef

# ===========================================================================
# Despliegue
# ===========================================================================
.PHONY: deploy
deploy: apply configure ## Despliegue completo: sortea los errores, crea la infra y la deja rota
	@printf '%b\n' ""
	@printf '%b\n' "$(GREEN)✓ Laboratorio desplegado con los errores: $$(cat $(ERR_FILE))$(NC)"
	@$(MAKE) --no-print-directory output

.PHONY: apply
apply: ## Crea la infraestructura con Terraform (3 EC2, SG, claves)
	@$(SELECT_ERRORS)
	@printf '%b\n' "$(BLUE)[1/2] Terraform: creando la infraestructura...$(NC)"
	@# El escenario 7 consiste en que el SG del DNS NO tenga las reglas de
	@# ingress para el puerto 53. Si el 7 esta entre los errores, se omiten.
	@if grep -qw 7 $(ERR_FILE); then \
		export TF_VAR_dns_sg_udp53_enabled=false; \
		printf '%b\n' "$(YELLOW)     El escenario 7 esta activo: el SG del DNS se creara SIN reglas de puerto 53.$(NC)"; \
	else \
		export TF_VAR_dns_sg_udp53_enabled=true; \
	fi; \
	export TF_VAR_dns_errors=$$(cat $(ERR_FILE)); \
	terraform -chdir=$(TF_DIR) init -input=false && \
	terraform -chdir=$(TF_DIR) apply -var-file="$(abspath $(TFVARS))" -input=false -auto-approve
	@chmod 600 $(TF_DIR)/.ssh/*.pem 2>/dev/null || true

.PHONY: configure
configure: ## Instala y configura el software e introduce los errores sorteados
	@if [ ! -f $(ERR_FILE) ]; then \
		$(SCRIPT) > $(ERR_FILE); \
		printf '%b\n' "$(BLUE)Errores de este despliegue: $(GREEN)$$(cat $(ERR_FILE))$(NC)"; \
	fi
	@printf '%b\n' "$(BLUE)[2/2] Ansible: instalando y configurando BIND9, nginx y la web...$(NC)"
	@test -f $(INVENTORY) || { \
		echo "$(RED)ERROR: no existe $(INVENTORY). Ejecuta 'make apply' primero.$(NC)"; \
		exit 1; }
	ANSIBLE_HOST_KEY_CHECKING=False ANSIBLE_ROLES_PATH=$(ANSIBLE_DIR)/roles \
		ansible-playbook -i $(INVENTORY) $(PLAYBOOK)

.PHONY: output
output: ## Muestra las IPs, el dominio y los errores introducidos
	@printf '%b\n' ""
	@printf '%b\n' "$(BLUE)══════════════════════════════════════════════════════════════$(NC)"
	@printf '%b\n' "  Laboratorio de Troubleshooting DNS"
	@printf '%b\n' "$(BLUE)══════════════════════════════════════════════════════════════$(NC)"
	@if [ -f $(ERR_FILE) ]; then \
		printf '%b\n' "  Errores introducidos: $(GREEN)$$(cat $(ERR_FILE))$(NC)"; \
	else \
		printf '%b\n' "  Errores introducidos: $(YELLOW)(sin desplegar)$(NC)"; \
	fi
	@terraform -chdir=$(TF_DIR) output 2>/dev/null || true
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

# ===========================================================================
# Limpieza
# ===========================================================================
.PHONY: destroy
destroy: ## Destruye la infraestructura del laboratorio
	@printf '%b\n' "$(RED)Destruyendo la infraestructura...$(NC)"
	terraform -chdir=$(TF_DIR) init -input=false
	terraform -chdir=$(TF_DIR) destroy -var-file="$(abspath $(TFVARS))" -auto-approve
	@rm -f $(ERR_FILE)
	@printf '%b\n' "$(GREEN)Infraestructura destruida.$(NC)"

.PHONY: clean
clean: ## Borra los ficheros locales generados (no toca AWS)
	@if [ -f $(TF_DIR)/terraform.tfstate ]; then \
		printf '%s\n' "$(YELLOW)Hay estado de Terraform: el laboratorio puede seguir desplegado en AWS.$(NC)"; \
		printf '%b\n' "$(YELLOW)Si lo destruyes, borra el estado y los recursos quedan huerfanos (y cobrandose).$(NC)"; \
		printf '%b\n' "$(YELLOW)Ejecuta 'make destroy' primero, o 'make clean-force' si sabes lo que haces.$(NC)"; \
		exit 1; \
	fi
	rm -rf $(TF_DIR)/.terraform $(TF_DIR)/.ssh
	rm -f $(TF_DIR)/*.tfstate $(TF_DIR)/*.tfstate.* $(TF_DIR)/crash.log
	rm -f $(INVENTORY) $(ERR_FILE)
	@printf '%b\n' "$(GREEN)Ficheros locales borrados.$(NC)"

.PHONY: clean-force
clean-force: ## Borra los ficheros locales aunque haya estado de Terraform (puede dejar recursos huerfanos en AWS)
	rm -rf $(TF_DIR)/.terraform $(TF_DIR)/.ssh
	rm -f $(TF_DIR)/*.tfstate $(TF_DIR)/*.tfstate.* $(TF_DIR)/crash.log
	rm -f $(INVENTORY) $(ERR_FILE)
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
