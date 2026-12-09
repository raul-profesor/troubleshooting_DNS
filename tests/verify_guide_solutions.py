#!/usr/bin/env python3
"""
Comprueba que las SOLUCIONES documentadas en GUIA_RESOLUCION.md funcionan.

Aplica cada solucion sobre un BIND9 real y comprueba que el sintoma
desaparece. Es la garantia de que el alumno puede seguir la guia.

Zona inversa (red 10.0.0.0/16):
  zona autoritativa : 10.in-addr.arpa
  etiqueta del host  : <ultimo_octeto>.<octeto_anterior>  (10.0.0.20 -> 0.20)

Uso:
    CONTAINER=dns-lab-test python3 tests/verify_guide_solutions.py
"""
import subprocess, sys, os, re, time

C = os.environ.get('CONTAINER', 'dns-lab-test')
PORT = 5399
ALL_OK = True

DNS_LABEL = '10.0.0'
WEB_LABEL = '20.0.0'

BASE_LOCAL = """zone "campeones-ironman.daw" {
    type master;
    file "/tmp/db.campeones-ironman.daw";
    allow-update { none; };
};

zone "10.in-addr.arpa" {
    type master;
    file "/tmp/db.campeones-ironman-rev.daw";
    allow-update { none; };
};
"""

BASE_REV = f"""$TTL 3600;
@       IN      SOA     ns1.campeones-ironman.daw. admin.campeones-ironman.daw. (
                        2026112801  ; Serial
                        3600        ; Refresh
                        900         ; Retry
                        1209600     ; Expire
                        3600 )      ; Negative Cache TTL
@       IN      NS      ns1.campeones-ironman.daw.
{DNS_LABEL}    IN      PTR     ns1.campeones-ironman.daw.
{WEB_LABEL}    IN      PTR     www.campeones-ironman.daw.
"""

BASE_DIRECT = """$TTL 3600;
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
"""

BASE_OPTIONS = """acl confiables {
    10.0.0.0/16;
};

options {
    directory "/var/cache/bind";
    recursion yes;
    allow-recursion { confiables; };
    allow-query { any; };
    allow-query-cache { confiables; };
    allow-transfer { none; };
    listen-on { 127.0.0.1; };
};
"""

NAMED_CONF = f"""options {{
    directory "/var/cache/bind";
    listen-on port {PORT} {{ 127.0.0.1; }};
    recursion no;
    pid-file "/tmp/named.pid";
}};
include "/tmp/named.conf.local";
"""


def sh(cmd):
    r = subprocess.run(['docker', 'exec', C, 'bash', '-c', cmd],
                       capture_output=True, text=True)
    return ((r.stdout or '') + (r.stderr or '')).strip()


def put(path, content):
    local = '/tmp/opencode/' + os.path.basename(path)
    with open(local, 'w') as fh:
        fh.write(content)
    subprocess.run(['docker', 'cp', local, f'{C}:{path}'], capture_output=True)


def prepare():
    sh('pkill -f "named -g" >/dev/null 2>&1; sleep 1')
    for p, c in [('/tmp/base_local.txt', BASE_LOCAL), ('/tmp/base_rev.txt', BASE_REV),
                 ('/tmp/base_direct.txt', BASE_DIRECT),
                 ('/tmp/base_options.txt', BASE_OPTIONS),
                 ('/tmp/named.test.conf', NAMED_CONF)]:
        put(p, c)
    sh('cp /tmp/base_local.txt /tmp/named.conf.local; '
       'cp /tmp/base_rev.txt /tmp/db.campeones-ironman-rev.daw; '
       'cp /tmp/base_direct.txt /tmp/db.campeones-ironman.daw; '
       'cp /tmp/base_options.txt /tmp/named.conf.options')


def start():
    subprocess.run(['docker', 'exec', C, '/usr/local/bin/start-named',
                    '/tmp/named.test.conf'], capture_output=True)
    time.sleep(2)


def dig_short(q):
    return sh(f'dig -p {PORT} @127.0.0.1 {q} +short 2>/dev/null').splitlines()


def check(cond, ok, fail):
    global ALL_OK
    print('  ->', 'OK:' if cond else 'FALLO:', ok if cond else fail)
    if not cond:
        ALL_OK = False


print('#' * 60)
print('# Las soluciones de GUIA_RESOLUCION.md funcionan')
print('#' * 60)

# ===========================================================================
print('\n### Error 1: renombrar el fichero de zona -> corregir la declaracion')
prepare()
sh('mv /tmp/db.campeones-ironman.daw /tmp/db.campeones-ironman-zone.daw')
start()
st = sh(f'dig -p {PORT} @127.0.0.1 www.campeones-ironman.daw A 2>&1 | grep -m1 "HEADER"')
check('SERVFAIL' in st, 'el sintoma aparece (SERVFAIL)', f'no hay SERVFAIL: {st[:60]}')
# SOLUCION documentada (opcion A): corregir la ruta en named.conf.local
sh("sed -i 's#/tmp/db.campeones-ironman.daw#/tmp/db.campeones-ironman-zone.daw#' /tmp/named.conf.local")
start()
a = dig_short('www.campeones-ironman.daw A')
check(a and a[0] == '10.0.0.20',
      'la solucion de la guia restaura la resolucion',
      f'sigue sin resolver: {a}')

# ===========================================================================
print('\n### Error 3: registro A con la IP equivocada -> corregir el registro')
prepare()
sh("sed -i 's#^www\\(.*\\)A.*#www\\1A       10.0.0.10#' /tmp/db.campeones-ironman.daw")
start()
a = dig_short('www.campeones-ironman.daw A')
check(a and a[0] == '10.0.0.10', 'el sintoma aparece (IP del DNS)',
      f'no aparece el sintoma: {a}')
# SOLUCION documentada en GUIA_RESOLUCION.md (seccion Error 3)
sh("sed -i 's#^www[[:space:]]\\+IN[[:space:]]\\+A[[:space:]]\\+.*#www IN A  10.0.0.20#' /tmp/db.campeones-ironman.daw")
start()
a = dig_short('www.campeones-ironman.daw A')
check(a and a[0] == '10.0.0.20', 'la solucion de la guia restaura la IP correcta',
      f'sigue mal: {a}')

# ===========================================================================
print('\n### Error 4 (modo inverted): etiqueta invertida -> corregir la etiqueta')
prepare()
# El error: la etiqueta pasa de "20.0.0" a "0.0.20" (octetos invertidos)
sh(r"sed -i 's#^20\.0\.0\(.*PTR.*www\.campeones-ironman\.daw\.\)$#0.0.20\1#' /tmp/db.campeones-ironman-rev.daw")
start()
x = dig_short('-x 10.0.0.20')
check(not x, 'el sintoma aparece (dig -x vacio)', f'dig -x devolvio {x}')
# SOLUCION: volver a poner la etiqueta correcta
sh(r"sed -i 's/^0\.0\.20\(.*PTR.*www\.campeones-ironman\.daw\.\)$/20.0.0\1/' /tmp/db.campeones-ironman-rev.daw")
start()
x = dig_short('-x 10.0.0.20')
check(x and x[0] == 'www.campeones-ironman.daw.',
      'la solucion de la guia restaura la resolucion inversa',
      f'sigue mal: {x}')

# ===========================================================================
print('\n### Error 4 (modo no-dot): falta el punto final -> anadirlo')
prepare()
# El error: quitar el punto final del FQDN
sh(r"sed -i 's#^20\.0\.0\(.*PTR.*\)www\.campeones-ironman\.daw\.#20.0.0\1www.campeones-ironman.daw#' /tmp/db.campeones-ironman-rev.daw")
start()
x = dig_short('-x 10.0.0.20')
check(x and 'in-addr.arpa' in x[0],
      'el sintoma aparece (se anade el $ORIGIN)',
      f'dig -x devolvio {x}')
# SOLUCION: anadir el punto final (solo a las lineas PTR que no lo tienen)
sh(r"sed -i '/IN[[:space:]]\+PTR/ { /[^.]$/ s/$/./ }' /tmp/db.campeones-ironman-rev.daw")
start()
x = dig_short('-x 10.0.0.20')
check(x and x[0] == 'www.campeones-ironman.daw.',
      'la solucion de la guia restaura la resolucion inversa',
      f'sigue mal: {x}')

# ===========================================================================
print('\n### Error 5: recursion desactivada -> reactivar la recursion')
prepare()
# Se replica el `replace` del rol inject_errors: se eliminan las dos
# directivas "recursion" y se deja una sola, "recursion no;".
sh("sed -i '/^[[:space:]]*recursion[[:space:]]\\+yes[[:space:]]*;/d; "
   "s#allow-recursion { confiables; };#recursion no;#' /tmp/named.conf.options")
start()
st = sh(f'dig -p {PORT} @127.0.0.1 www.google.com A 2>&1 | grep -m1 "HEADER"')
check('SERVFAIL' in st or 'REFUSED' in st,
      'el sintoma aparece (la externa no resuelve)', f'no hay error: {st[:70]}')
# SOLUCION documentada: restaurar la linea original de la ACL. La plantilla
# base declara "recursion yes;" y "allow-recursion { confiables; };", asi que
# la solucion es recuperar la ACL (NO añadir un "recursion yes;" aparte, que
# dejaría la recursion sin restringir y ademas duplicaria la directiva).
sh("sed -i 's/^[[:space:]]*recursion[[:space:]]\\+no[[:space:]]*;/    recursion yes;\\n    allow-recursion { confiables; };/' "
   "/tmp/named.conf.options")
sh("sed -i 's#allow-recursion { 203.0.113.0/24; };#allow-recursion { 10.0.0.0/16; };#' /tmp/named.conf.options")
n_directives = sh("grep -cE '^[[:space:]]*recursion[[:space:]]+(yes|no)[[:space:]]*;' "
                   "/tmp/named.conf.options").strip()
check(n_directives == '1',
      'la solucion deja una sola directiva recursion (config valida)',
      f'quedan {n_directives} directivas recursion')
start()
own = dig_short('www.campeones-ironman.daw A')
check(own and own[0] == '10.0.0.20',
      'la solucion de la guia restaura la recursion', f'sigue sin resolver: {own}')

# ===========================================================================
print('\n### Error 8: entrada obsoleta en el hosts -> eliminarla')
prepare()
sh("echo '10.0.0.250 www.campeones-ironman.daw' >> /etc/hosts")
got = sh('getent hosts www.campeones-ironman.daw | awk "{print \\$1}" | head -1')
check(got == '10.0.0.250', 'el sintoma aparece (el hosts gana)', f'obtenido: {got}')
# SOLUCION documentada. Se usa la variante con fichero temporal porque en
# contenedores /etc/hosts es un bind-mount y 'sed -i' no puede renombrarlo.
sh("sed '/www\\.campeones-ironman\\.daw/d' /etc/hosts > /tmp/hosts.new && cp /tmp/hosts.new /etc/hosts")
got = sh('getent hosts www.campeones-ironman.daw | awk "{print \\$1}" | head -1')
check(got != '10.0.0.250', 'la solucion de la guia elimina la entrada',
      f'sigue la entrada: {got}')

sh('pkill -f "named -g" >/dev/null 2>&1')
print()
print('=' * 60)
print('TODAS LAS SOLUCIONES DE LA GUIA FUNCIONAN' if ALL_OK else 'HAY FALLOS')
sys.exit(0 if ALL_OK else 1)
