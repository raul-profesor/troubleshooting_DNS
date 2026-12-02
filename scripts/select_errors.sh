#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Sorteo de la combinacion de errores del laboratorio de troubleshooting DNS.
#
# El enunciado pide que en cada despliegue se introduzcan 3 de los 7 errores
# "al azar". Pero los errores NO son independientes: algunos se ENMASCARAN
# entre si y hacen el ejercicio irresoluble.
#
#   - El error 2 (BIND no arranca) enmascara a todos los demas: sin servicio
#     no hay resolucion, asi que el alumno no puede observar el sintoma de
#     ningun otro error.
#   - El error 1 (la zona no se carga) enmascara a 3, 4 y 5: no hay registros
#     que consultar.
#   - El error 7 (no hay conectividad con el servidor) enmascara a 3, 4 y 5:
#     las consultas nunca llegan al servidor.
#
# De las 35 ternas posibles sobre 7 elementos, solo 5 son resolubles. Sortear
# de forma uniforme sobre las 35 produciria un ejercicio imposible el 85,7%
# de las veces. Por eso se sortea SOLO entre las ternas compatibles.
#
# Uso:
#   ./scripts/select_errors.sh              # sortea 3 errores
#   ./scripts/select_errors.sh 2            # fuerza el error 2 (en solitario)
#   ./scripts/select_errors.sh 3,4,5        # fuerza una terna concreta
#   ./scripts/select_errors.sh --list       # muestra las ternas validas
#
# Salida: la terna en formato "3,4,5" (stdout).
# Codigo de salida: 1 si la terna solicitada no es valida.
# ---------------------------------------------------------------------------
set -euo pipefail

# --- Las 5 ternas pedagogicamente validas -----------------------------------
# (1,7,8) zona vacia + red + hosts : tres capas distintas, nada se tapa.
# (3,4,5) registro A + PTR + recursion : tres directivas/ficheros distintos.
# (3,4,8) (3,5,8) (4,5,8)            : combinaciones de registros y cliente.
VALID_COMBINATIONS=(
  "1,7,8"
  "3,4,5"
  "3,4,8"
  "3,5,8"
  "4,5,8"
)

# --- Comprobacion de una terna arbitraria -----------------------------------
# Devuelve 0 si la terna es valida, 1 si no, y explica por que en stderr.
is_valid_combination() {
  local combo="$1"

  # Sin duplicados y sin valores fuera de rango.
  if ! [[ "$combo" =~ ^[0-9]+(,[0-9]+)*$ ]]; then
    echo "La terna '$combo' no tiene un formato valido." >&2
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
        echo "El escenario '$n' no existe. Validos: 1, 2, 3, 4, 5, 7, 8." >&2
        return 1
        ;;
    esac
    if [[ "$seen" == *",$n,"* ]]; then
      echo "El escenario '$n' esta repetido." >&2
      return 1
    fi
    seen="$seen,$n,"
  done

  # El error 2 (BIND no arranca) enmascara a todos los demas.
  if [[ "$seen" == *",2,"* && ${#items[@]} -gt 1 ]]; then
    echo "El error 2 (BIND no arranca) enmascara a todos los demas errores:" >&2
    echo "si el servicio no esta arrancado, el alumno no puede observar el" >&2
    echo "sintoma de ningun otro error. Solo puede desplegarse en solitario." >&2
    return 1
  fi

  # Los errores 1 y 7 enmascaran a 3, 4 y 5.
  for masker in 1 7; do
    if [[ "$seen" == *",$masker,"* ]]; then
      for masked in 3 4 5; do
        if [[ "$seen" == *",$masked,"* ]]; then
          case "$masker" in
            1) why="la zona no se carga, asi que no hay registros que consultar" ;;
            7) why="no hay conectividad con el servidor, asi que las consultas nunca llegan" ;;
          esac
          echo "El error $masker enmascara al error $masked: $why." >&2
          return 1
        fi
      done
    fi
  done

  # Una terna valida, por construccion, esta en la lista blanca.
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

  echo "La terna '$combo' no esta en la lista de combinaciones validas." >&2
  echo "Validas: ${VALID_COMBINATIONS[*]}" >&2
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
    exit 0
    ;;
  "")
    # Sortear una de las validas.
    total=${#VALID_COMBINATIONS[@]}
    idx=$(( RANDOM % total ))
    echo "${VALID_COMBINATIONS[$idx]}"
    exit 0
    ;;
  *)
    # Terna forzada: se valida antes de devolverla.
    if is_valid_combination "$ARG"; then
      echo "$ARG"
      exit 0
    fi
    exit 1
    ;;
esac
