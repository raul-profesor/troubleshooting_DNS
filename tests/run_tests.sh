#!/usr/bin/env bash
# ===========================================================================
# Tests del laboratorio de Troubleshooting DNS
#
# Levanta un contenedor con BIND9 real y comprueba que cada error se
# introduce correctamente y produce el sintoma esperado, sin romper el
# resto del servicio.
#
#   make test
#
# Requiere Docker. NO toca AWS: todo ocurre dentro del contenedor.
# ===========================================================================
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONTAINER="dns-lab-test"
IMAGE="ubuntu:24.04"

RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; BLUE=$'\033[0;34m'; NC=$'\033[0m'

cleanup() {
  docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
}
trap cleanup EXIT

printf '%b\n' "${BLUE}=== Tests del laboratorio de Troubleshooting DNS ===${NC}"
printf '%b\n' ""

# --- Contenedor con BIND9 ---------------------------------------------------
printf '%b\n' "${BLUE}[1/4] Preparando el contenedor con BIND9...${NC}"
cleanup
docker run --rm -d --name "$CONTAINER" "$IMAGE" sleep 3600 >/dev/null
docker exec "$CONTAINER" bash -c '
  apt-get update -qq >/dev/null 2>&1
  apt-get install -y -qq bind9 bind9utils dnsutils python3 >/dev/null 2>&1
' >/dev/null

docker cp "$DIR/start-named.sh" "$CONTAINER:/usr/local/bin/start-named" >/dev/null
docker exec "$CONTAINER" chmod +x /usr/local/bin/start-named

# --- Tests ------------------------------------------------------------------
printf '%b\n' "${BLUE}[2/4] Verificando los errores inyectados...${NC}"
if CONTAINER="$CONTAINER" python3 "$DIR/verify_injected_errors.py"; then
  E4_OK=1
else
  E4_OK=0
fi

printf '%b\n' ""
printf '%b\n' "${BLUE}[3/4] Verificando los 3 modos del error 4...${NC}"
if bash "$DIR/verify_error4_modes.sh"; then
  MODES_OK=1
else
  MODES_OK=0
fi

printf '%b\n' ""
printf '%b\n' "${BLUE}[4/4] Verificando las soluciones de la GUIA_RESOLUCION.md...${NC}"
if CONTAINER="$CONTAINER" python3 "$DIR/verify_guide_solutions.py"; then
  GUIDE_OK=1
else
  GUIDE_OK=0
fi

# --- Resultado --------------------------------------------------------------
printf '%b\n' ""
if [ "$E4_OK" = "1" ] && [ "$MODES_OK" = "1" ] && [ "$GUIDE_OK" = "1" ]; then
  printf '%b\n' "${GREEN}✓ Todos los tests pasan${NC}"
  exit 0
fi
printf '%b\n' "${RED}✗ Hay tests que fallan${NC}"
exit 1
