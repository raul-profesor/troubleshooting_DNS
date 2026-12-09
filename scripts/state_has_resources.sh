#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Comprueba si el estado de Terraform sigue trackeando recursos en AWS.
#
# Se usa en el target 'clean' del Makefile para NO borrar el estado si el
# laboratorio sigue desplegado: borrarlo dejaria los recursos huerfanos (y
# cobrandose) en AWS, sin forma de destruirlos despues.
#
# Por que NO se usa 'terraform state list':
#
#   - Ese comando necesita los providers instalados en .terraform/, que es
#     justamente lo que 'clean' va a borrar. Si se usa, el comando falla con
#     "Required plugins are not installed", no imprime nada y el guard
#     pasaria SIEMPRE, dejando el bucle de seguridad inservible.
#   - Ademas requiere inicializar el directorio de trabajo, lo que implica
#     descargar providers: lento y dependiente de la red.
#
# En su lugar se lee directamente el fichero de estado (JSON) y se cuentan los
# recursos gestionados. Es una operacion local, rapida y sin dependencias.
#
# Salida: 0 si el estado sigue trackeando recursos, 1 si esta vacio o no
#         se puede leer.
# ---------------------------------------------------------------------------
set -euo pipefail

TFSTATE="${1:-terraform/terraform.tfstate}"

# Sin fichero de estado no hay nada que trackear.
[ -f "$TFSTATE" ] || exit 1

# Si el estado no se puede leer o parsear, se asume lo peor: puede haber
# recursos en AWS que no sabemos gestionar. better safe than sorry.
count="$(python3 - "$TFSTATE" <<'PY' 2>/dev/null || true
import json
import sys

try:
    with open(sys.argv[1]) as fh:
        state = json.load(fh)
except Exception:
    # Estado ilegible o corrupto: no se puede afirmar que este vacio.
    print("unknown")
    raise SystemExit(0)

resources = state.get("resources") or []
managed = [r for r in resources if r.get("mode", "managed") == "managed"]

# Cada recurso gestionado puede tener instancias. Se cuentan los recursos,
# no las instancias, que es lo que importa para el aviso.
print(len(managed))
PY
)"

case "$count" in
    ""|unknown)
        # No se ha podido determinar: se avisa al usuario.
        echo "unknown" >&2
        exit 0
        ;;
    0)
        # Estado vacio: el laboratorio ya no esta desplegado (o se destruyo).
        exit 1
        ;;
    *)
        # Hay recursos trackeados: el laboratorio puede seguir en AWS.
        exit 0
        ;;
esac
