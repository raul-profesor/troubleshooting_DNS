#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Sorteo de la combinacion de errores del laboratorio de troubleshooting DNS.
#
# El enunciado pide que en cada despliegue se introduzcan errores "al azar".
# Pero los errores NO son independientes: algunos se ENMASCARAN entre si y
# hacen el ejercicio irresoluble.
#
#   - El error 2 (BIND no arranca) enmascara a todos los demas: sin servicio
#     no hay resolucion, asi que el alumno no puede observar el sintoma de
#     ningun otro error.
#   - El error 1 (la zona no se carga) enmascara a 3, 4 y 5: no hay registros
#     que consultar.
#   - El error 7 (no hay conectividad con el servidor) enmascara a 3, 4 y 5:
#     las consultas nunca llegan al servidor.
#
# Por eso se sortea SOLO entre las combinaciones compatibles: sortear de
# forma uniforme sobre todas las posibles produciria un ejercicio imposible
# la mayoria de las veces.
#
# Se sortean COMBINACIONES DE 2 O 3 ERRORES (no siempre 3), para que el
# alumno se encuentre con Exigencias variables y el azar se reparta mejor
# entre los siete errores.
#
# De las 35 ternas posibles sobre 7 elementos, solo 5 son resolubles, y de
# los 21 pares posibles, solo 9 lo son. En total, 14 combinaciones compatibles.
#
# El error 2 se puede forzar a mano ("select_errors.sh 2"), pero NO entra en
# el sorteo: tapa a todos los demas, asi que solo tiene sentido como
# escenario de sesion introductoria.
#
# Uso:
#   ./scripts/select_errors.sh              # sortea una combinacion
#   ./scripts/select_errors.sh 2            # fuerza el error 2 (en solitario)
#   ./scripts/select_errors.sh 3,4,5        # fuerza una combinacion concreta
#   ./scripts/select_errors.sh --list       # muestra las combinaciones validas
#
# Salida: la combinacion en formato "3,4,5" o "3,4" (stdout).
# Codigo de salida: 1 si la combinacion solicitada no es valida.
# ---------------------------------------------------------------------------
set -euo pipefail

# --- Las 14 combinaciones pedagogicamente validas ----------------------------
#
# TERNAS (5): tres errores a la vez.
#   (1,7,8) zona vacia + red + hosts : tres capas distintas, nada se tapa.
#   (3,4,5) registro A + PTR + recursion : tres directivas/ficheros distintos.
#   (3,4,8) (3,5,8) (4,5,8)            : combinaciones de registros y cliente.
#
# PARES (9): dos errores a la vez. Antes no se desplegaban nunca, porque la
# lista solo contenia ternas, y eso hacia que el azar se concentrase en
# los errores 3, 4, 5 y 8.
#   (1,7) (1,8)      zona/red + hosts
#   (3,4) (3,5) (3,8) registro A + PTR/recursion/hosts
#   (4,5) (4,8)      PTR + recursion/hosts
#   (5,8) (7,8)      recursion/hosts
#
# Con estas 14, cada error sale con una frecuencia mucho mas repartida:
# el 3, el 4 y el 5 pasan del 60% al 43%, y el 8 del 80% al 64%.
VALID_COMBINATIONS=(
  # --- Ternas ---
  "1,7,8"
  "3,4,5"
  "3,4,8"
  "3,5,8"
  "4,5,8"
  # --- Pares ---
  "1,7"
  "1,8"
  "3,4"
  "3,5"
  "3,8"
  "4,5"
  "4,8"
  "5,8"
  "7,8"
)

# --- Comprobacion de una combinacion arbitraria -----------------------------
# Devuelve 0 si la combinacion es valida, 1 si no, y explica por que en stderr.
is_valid_combination() {
  local combo="$1"

  # Sin duplicados y sin valores fuera de rango.
  if ! [[ "$combo" =~ ^[0-9]+(,[0-9]+)*$ ]]; then
    echo "La configuracion recibida no es valida." >&2
    return 1
  fi

  local -a items=()
  IFS=',' read -r -a items <<< "$combo"
  local seen=""
  for n in "${items[@]}"; do
    n="${n// /}"
    case "$n" in
      1|2|3|4|5|7|8) ;;
      *)
        echo "La configuracion recibida no es valida." >&2
        return 1
        ;;
    esac
    if [[ "$seen" == *",$n,"* ]]; then
      echo "La configuracion recibida no es valida." >&2
      return 1
    fi
    seen="$seen,$n,"
  done

  # Una combinacion valida tiene 2 o 3 errores (salvo el error 2 en solitario,
  # que se comprueba mas abajo). Un unico error (distinto del 2) no es un
  # escenario de laboratorio: el enunciado pide una averia multiple.
  if [ "${#items[@]}" -lt 2 ] && [ "$combo" != "2" ]; then
    echo "La configuracion recibida no es valida: se requieren 2 o 3 errores." >&2
    return 1
  fi

  # El error 2 (BIND no arranca) enmascara a todos los demas.
  if [[ "$seen" == *",2,"* && ${#items[@]} -gt 1 ]]; then
    echo "La configuracion recibida no es valida." >&2
    return 1
  fi

  # Los errores 1 y 7 enmascaran a 3, 4 y 5.
  for masker in 1 7; do
    if [[ "$seen" == *",$masker,"* ]]; then
      for masked in 3 4 5; do
        if [[ "$seen" == *",$masked,"* ]]; then
          echo "La configuracion recibida no es valida." >&2
          return 1
        fi
      done
    fi
  done

  # Una combinacion valida, por construccion, esta en la lista blanca.
  # Excepcion: el error 2 en solitario es valido (y lo es precisamente porque
  # no puede combinarse con nada). El profesor puede forzarlo para preparar
  # una sesion introductoria sobre el ciclo de vida del servicio.
  if [[ "$combo" == "2" ]]; then
    return 0
  fi

  local c
  for c in "${VALID_COMBINATIONS[@]}"; do
    if [[ "$c" == "$combo" ]]; then
      return 0
    fi
  done

  echo "La configuracion recibida no es valida." >&2
  return 1
}

# --- Argumentos --------------------------------------------------------------
ARG="${1:-}"

case "$ARG" in
  --list)
    echo "Combinaciones validas de errores:"
    for c in "${VALID_COMBINATIONS[@]}"; do
      echo "  $c"
    done
    echo
    echo "El error 2 tambien es valido en solitario, pero NO entra en el sorteo:"
    echo "  2    (solo de forma manual: 'make deploy ERRORS=2')"
    exit 0
    ;;
  --check)
    # Comprueba que la lista blanca es coherente con las reglas de
    # enmascaramiento. Lo usa `make check`.
    for c in "${VALID_COMBINATIONS[@]}"; do
      if ! is_valid_combination "$c"; then
        echo "FALLO: la combinacion '$c' esta en la lista pero no es valida." >&2
        exit 1
      fi
    done
    echo "OK: las ${#VALID_COMBINATIONS[@]} combinaciones de la lista son validas."

    # Comprobacion extra: ninguna combinacion puede estar repetida. Sin esto,
    # un error duplicado en la lista inflaria su frecuencia sin que el
    # "--check" se quejase.
    local_dupes=$(printf '%s\n' "${VALID_COMBINATIONS[@]}" | sort | uniq -d)
    if [ -n "$local_dupes" ]; then
      echo "FALLO: hay combinaciones repetidas en la lista:" >&2
      echo "$local_dupes" >&2
      exit 1
    fi
    echo "OK: no hay combinaciones repetidas."

    # Comprobacion extra: cada error debe salir en alguna combinacion, para
    # que ninguno quede inalcanzable.
    for e in 1 3 4 5 7 8; do
      if ! printf '%s\n' "${VALID_COMBINATIONS[@]}" | grep -qE "(^|,)$e(,|\$)"; then
        echo "FALLO: el error $e no aparece en ninguna combinacion." >&2
        exit 1
      fi
    done
    echo "OK: todos los errores del sorteo son alcanzables."
    exit 0
    ;;
  --validate-file)
    # Valida el contenido de un fichero con la combinacion de errores.
    # Lo usa 'make configure' para detectar un .dns_errors corrupto: sin
    # esta comprobacion, el despliegue continuaria con un valor invalido
    # sin avisar de nada.
    file="${2:-}"
    if [ ! -f "$file" ]; then
      echo "El fichero '$file' no existe." >&2
      exit 1
    fi
    combo="$(tr -d '[:space:]' < "$file")"
    if is_valid_combination "$combo"; then
      exit 0
    fi
    echo "La combinacion guardada en '$file' no es valida." >&2
    exit 1
    ;;
  "")
    # Sortear una de las validas.
    total=${#VALID_COMBINATIONS[@]}
    idx=$(( RANDOM % total ))
    echo "${VALID_COMBINATIONS[$idx]}"
    exit 0
    ;;
  *)
    # Combinacion forzada: se valida antes de devolverla.
    if is_valid_combination "$ARG"; then
      echo "$ARG"
      exit 0
    fi
    exit 1
    ;;
esac
