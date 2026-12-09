#!/usr/bin/env bash
# ===========================================================================
# Verifica los 3 modos del error 4 (resolucion inversa) del rol inject_errors.
#
# Extrae el bloque Python DEL ROL (no una copia), lo renderiza con los
# valores de prueba y lo ejecuta en un contenedor con BIND9 real. Despues
# comprueba con `dig -x` que la resolucion inversa falla de verdad y que la
# resolucion DIRECTA sigue funcionando.
#
# Zona inversa (red 10.0.0.0/16):
#   zona autoritativa : 10.in-addr.arpa
#   etiqueta del host  : tres ultimos octetos invertidos (10.0.0.20 -> 20.0.0)
#
# Uso (normalmente a traves de `make test`):
#   CONTAINER=dns-lab-test bash tests/verify_error4_modes.sh
# ===========================================================================
set -u

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
C="${CONTAINER:-dns-lab-test}"
WORK="${WORK:-/tmp/opencode}"
PORT=5399
ALL_OK=1

# El directorio de trabajo debe existir: aqui se escribe el script Python que
# luego se copia al contenedor. Si no existe, 'docker cp' falla.
mkdir -p "$WORK"

ROLE="$DIR/../ansible/roles/inject_errors/tasks/main.yml"

# --- Renderiza el bloque Python del ROL con los valores de prueba ----------
render() {
  python3 - "$1" "$WORK/rb.py" "$ROLE" <<'PY'
import yaml, re, json, sys
mode, outfile, role = sys.argv[1], sys.argv[2], sys.argv[3]
TASKS = yaml.safe_load(open(role))

def task_cmd(t):
    """Devuelve el comando de shell de una tarea.

    En YAML, 'ansible.builtin.shell' puede ser un dict con la clave 'cmd' o
    directamente un string (bloque escalar). Se contemplan las dos formas.
    """
    sh = t.get('ansible.builtin.shell')
    if sh is None:
        return ''
    if isinstance(sh, str):
        return sh
    return sh.get('cmd', '') or ''

# La tarea del error 4 es la UNICA cuyo bloque Python inyecta el PTR roto.
# Se localiza por su contenido (contiene 'PYEOF' y trabaja con la zona
# inversa) en lugar de por su nombre, porque el nombre de la tarea ha
# cambiado varias veces y no debe acoplar el test a el.
candidates = [x for x in TASKS
              if isinstance(x, dict)
              and 'PYEOF' in task_cmd(x)
              and 'reverse_file' in task_cmd(x)]
assert len(candidates) == 1, \
    f'se esperaba 1 tarea con el bloque Python del error 4, hay {len(candidates)}'
t = candidates[0]
py = re.search(r"<<'PYEOF'\n(.*?)\nPYEOF", task_cmd(t), re.S).group(1)
vals = {
    '{{ bind9_zone_reverse_file | to_json }}': json.dumps('/tmp/db.campeones-ironman-rev.daw'),
    "{{ web_private_ip.split('.')[3] | to_json }}": json.dumps('20'),
    "{{ (web_private_ip.split('.')[3] ~ '.' ~ web_private_ip.split('.')[2] ~ '.' ~ web_private_ip.split('.')[1]) | to_json }}":
        json.dumps('20.0.0'),
    '{{ inject_unknown_ptr_name | to_json }}':
        json.dumps('servidor-inexistente.campeones-ironman.daw'),
    '{{ inject_reverse_error_mode | to_json }}': json.dumps(mode),
    '{{ web_private_ip | to_json }}': json.dumps('10.0.0.20'),
}
for k, v in vals.items():
    py = py.replace(k, v)
assert '{{' not in py, 'quedan expresiones Jinja sin renderizar'
open(outfile, 'w').write(py)
PY
}

reset_files() {
  # Para el named ANTES de restaurar los ficheros: si no, puede quedarse con
  # la version cacheada de la zona.
  docker exec "$C" bash -c 'pkill -f "named -g" >/dev/null 2>&1; sleep 1' >/dev/null 2>&1
  docker exec "$C" bash -c '
    cp /tmp/base_local.txt /tmp/named.conf.local
    cp /tmp/base_rev.txt /tmp/db.campeones-ironman-rev.daw
    cp /tmp/base_direct.txt /tmp/db.campeones-ironman.daw
  ' >/dev/null 2>&1
}

dig_at() {
  docker exec "$C" bash -c "dig -p $PORT @127.0.0.1 $1 +short" 2>/dev/null | head -1
}

# --- Ficheros base ----------------------------------------------------------
cat > "$WORK/base_local.txt" <<'EOF'
zone "campeones-ironman.daw" {
    type master;
    file "/tmp/db.campeones-ironman.daw";
    allow-update { none; };
};

zone "10.in-addr.arpa" {
    type master;
    file "/tmp/db.campeones-ironman-rev.daw";
    allow-update { none; };
};
EOF

cat > "$WORK/base_rev.txt" <<'EOF'
$TTL 3600;
@       IN      SOA     ns1.campeones-ironman.daw. admin.campeones-ironman.daw. (
                        2026112801  ; Serial
                        3600        ; Refresh
                        900         ; Retry
                        1209600     ; Expire
                        3600 )      ; Negative Cache TTL
@       IN      NS      ns1.campeones-ironman.daw.
10.0.0  IN      PTR     ns1.campeones-ironman.daw.
20.0.0  IN      PTR     www.campeones-ironman.daw.
EOF

cat > "$WORK/base_direct.txt" <<'EOF'
$TTL 3600;
@       IN      SOA     ns1.campeones-ironman.daw. admin.campeones-ironman.daw. (
                        2026112801  ; Serial
                        3600        ; Refresh
                        900         ; Retry
                        1209600     ; Expire
                        3600 )      ; Negative Cache TTL
@       IN      NS      ns1.campeones-ironman.daw.
ns1     IN      A       10.0.0.10
ns1     IN      A       10.0.0.10
www   IN      A       10.0.0.20
EOF

cat > "$WORK/named.test.conf" <<EOF
options {
    directory "/var/cache/bind";
    listen-on port $PORT { 127.0.0.1; };
    recursion no;
    pid-file "/tmp/named.pid";
};
include "/tmp/named.conf.local";
EOF

for f in base_local.txt base_rev.txt base_direct.txt named.test.conf; do
  docker cp "$WORK/$f" "$C:/tmp/$f" >/dev/null
done

# --- CASO BASE --------------------------------------------------------------
echo "############ CASO BASE (sin error 4) ############"
reset_files
docker exec "$C" /usr/local/bin/start-named /tmp/named.test.conf >/dev/null
BASE_X=$(dig_at "-x 10.0.0.20")
BASE_A=$(dig_at "www.campeones-ironman.daw A")
echo "  dig -x 10.0.0.20 = [$BASE_X]"
echo "  dig A  www     = [$BASE_A]"
if [ "$BASE_X" = "www.campeones-ironman.daw." ] && [ "$BASE_A" = "10.0.0.20" ]; then
  echo "  -> OK: la instalacion correcta resuelve directo e inverso"
else
  echo "  -> FALLO en el caso base"; ALL_OK=0
fi
echo

# --- Los tres modos ---------------------------------------------------------
for MODE in inverted no-dot unknown; do
  echo "############ MODO $MODE ############"
  render "$MODE"
  docker cp "$WORK/rb.py" "$C:/tmp/rb.py" >/dev/null
  reset_files
  echo "  base:     $(docker exec "$C" bash -c 'grep PTR /tmp/db.campeones-ironman-rev.daw | tail -1')"
  docker exec "$C" python3 /tmp/rb.py
  echo "  PTR:      $(docker exec "$C" bash -c 'grep PTR /tmp/db.campeones-ironman-rev.daw | tail -1')"
  echo "  checkzone: $(docker exec "$C" bash -c 'named-checkzone 10.in-addr.arpa /tmp/db.campeones-ironman-rev.daw 2>&1 | tail -1')"
  docker exec "$C" /usr/local/bin/start-named /tmp/named.test.conf >/dev/null
  X=$(dig_at "-x 10.0.0.20")
  A=$(dig_at "www.campeones-ironman.daw A")
  echo "  dig -x 10.0.0.20 = [$X]"
  echo "  dig A  www     = [$A]"
  if [ "$X" != "www.campeones-ironman.daw." ] && [ "$A" = "10.0.0.20" ]; then
    echo "  -> OK: la inversa falla y la directa sigue funcionando"
  else
    echo "  -> FALLO"; ALL_OK=0
  fi
  echo
done

docker exec "$C" bash -c 'pkill -f "named -g"' >/dev/null 2>&1

echo "===================================================="
if [ $ALL_OK -eq 1 ]; then
  echo "TODOS LOS MODOS DEL ERROR 4 FUNCIONAN"
else
  echo "HAY FALLOS"
fi
exit $((1 - ALL_OK))
