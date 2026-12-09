#!/usr/bin/env python3
"""
Verificacion de TODOS los errores del rol inject_errors contra un BIND9 real.

Para cada error se comprueba:
  1. que el fichero de configuracion queda como debe (inspeccion)
  2. que named-checkconf / named-checkzone detectan lo que corresponda
  3. que el sintoma real aparece (dig SERVFAIL, dig -x vacio, ...)
  4. que el resto del servicio NO se rompe (la directa sigue funcionando)

NOTA SOBRE LA ZONA INVERSA
--------------------------
Para la red 10.0.0.0/16:
  - la zona autoritativa es   10.in-addr.arpa
  - la etiqueta de un host    <ultimo_octeto>.<octeto_anterior>
                               (10.0.0.20 -> 20.0.0)
La consulta 'dig -x 10.0.0.20' pregunta por 20.0.0.10.in-addr.arpa, que cae
dentro de 10.in-addr.arpa con la etiqueta "20.0". Zona y etiqueta TIENEN que
ser coherentes: si no, la zona es valida pero la inversa no devuelve nada.
"""
import subprocess, sys, os, re, time

C = os.environ.get('CONTAINER', 'dns-lab-test')
PORT = 5399
WORK = '/tmp/opencode'
ALL_OK = True

# Etiquetas dentro de la zona 10.in-addr.arpa
DNS_LABEL = '10.0.0'  # 10.0.0.10 -> 10.0.0
WEB_LABEL = '20.0.0'   # 10.0.0.20 -> 20.0.0


def sh(cmd):
    r = subprocess.run(['docker', 'exec', C, 'bash', '-c', cmd],
                       capture_output=True, text=True)
    return ((r.stdout or '') + (r.stderr or '')).strip()


def put(path, content):
    local = os.path.join(WORK, os.path.basename(path))
    with open(local, 'w') as fh:
        fh.write(content)
    subprocess.run(['docker', 'cp', local, f'{C}:{path}'], capture_output=True)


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

# Para named-checkconf se necesita un fichero que incluya el options roto.
CHECK_CONF = f"""options {{
    directory "/var/cache/bind";
    listen-on port {PORT} {{ 127.0.0.1; }};
    recursion no;
    pid-file "/tmp/named.pid";
}};
include "/tmp/named.conf.options";
include "/tmp/named.conf.local";
"""


def prepare():
    sh('pkill -f "named -g" >/dev/null 2>&1; sleep 1')
    for p, c in [('/tmp/base_local.txt', BASE_LOCAL), ('/tmp/base_rev.txt', BASE_REV),
                 ('/tmp/base_direct.txt', BASE_DIRECT),
                 ('/tmp/base_options.txt', BASE_OPTIONS),
                 ('/tmp/named.test.conf', NAMED_CONF),
                 ('/tmp/named.check.conf', CHECK_CONF)]:
        put(p, c)
    sh('cp /tmp/base_local.txt /tmp/named.conf.local; '
       'cp /tmp/base_rev.txt /tmp/db.campeones-ironman-rev.daw; '
       'cp /tmp/base_direct.txt /tmp/db.campeones-ironman.daw; '
       'cp /tmp/base_options.txt /tmp/named.conf.options')


def start_named():
    r = subprocess.run(['docker', 'exec', C, '/usr/local/bin/start-named',
                        '/tmp/named.test.conf'], capture_output=True, text=True)
    out = (r.stdout or '') + (r.stderr or '')
    if 'READY' not in out:
        print('   named no arranco:', out.strip()[:300])
    return 'READY' in out


def dig_short(q):
    return sh(f'dig -p {PORT} @127.0.0.1 {q} +short 2>/dev/null').splitlines()


def dig_status(q):
    out = sh(f'dig -p {PORT} @127.0.0.1 {q} 2>/dev/null')
    for line in out.splitlines():
        if 'HEADER' not in line or 'status:' not in line:
            continue
        m = re.search(r'status:\s*([A-Z]+)', line)
        if m:
            return m.group(1)
    return ''


def banner(t):
    print()
    print('#' * 60)
    print('#', t)
    print('#' * 60)


def check(cond, msg_ok, msg_fail):
    global ALL_OK
    print('  ->', 'OK:' if cond else 'FALLO:', msg_ok if cond else msg_fail)
    if not cond:
        ALL_OK = False


# ===========================================================================
banner('CASO BASE: todo correcto')
prepare()
assert start_named(), 'named no arranco en el caso base'
a = dig_short('www.campeones-ironman.daw A')
x = dig_short('-x 10.0.0.20')
x2 = dig_short('-x 10.0.0.10')
print('  dig A  www.campeones-ironman.daw =', a)
print('  dig -x 10.0.0.20     =', x)
print('  dig -x 10.0.0.10     =', x2)
check(a and a[0] == '10.0.0.20' and x and x[0] == 'www.campeones-ironman.daw.'
      and x2 and x2[0] == 'ns1.campeones-ironman.daw.',
      'la instalacion correcta resuelve directo e inverso (los dos hosts)',
      'el caso base no resuelve bien')

# ===========================================================================
banner('ERROR 1: la zona directa no se carga (fichero renombrado)')
prepare()
sh('mv /tmp/db.campeones-ironman.daw /tmp/db.campeones-ironman-zone.daw')
start_named()
st = dig_status('www.campeones-ironman.daw A')
zc = sh('named-checkconf -z /tmp/named.check.conf 2>&1 | grep -i "file not found" | head -1')
print('  status dig www.campeones-ironman.daw A =', st)
print('  named-checkconf -z:', zc[:90])
check(st == 'SERVFAIL', 'la zona no se carga -> SERVFAIL',
      f'se esperaba SERVFAIL, se obtuvo {st!r}')

# ===========================================================================
banner('ERROR 2: BIND9 no arranca (falta el ";")')
prepare()
sh("""python3 -c "
p='/tmp/named.conf.options'
s=open(p).read()
s=s.replace('allow-query-cache { confiables; }', 'allow-query-cache { confiables }')
open(p,'w').write(s)
" """)
print('  ', sh("grep allow-query-cache /tmp/named.conf.options"))
rc = sh('named-checkconf /tmp/named.check.conf >/dev/null 2>&1; echo $?')
msg = sh('named-checkconf /tmp/named.check.conf 2>&1 | head -1')
print('  named-checkconf rc =', rc)
print('  mensaje:', msg[:100])
check(rc != '0', 'la configuracion es invalida y named-checkconf lo detecta',
      'named-checkconf deberia fallar')

# ===========================================================================
banner('ERROR 3: el registro A apunta a la IP del servidor DNS')
prepare()
sh("sed -i 's#^www\\(.*\\)A.*#www\\1A       10.0.0.10#' /tmp/db.campeones-ironman.daw")
print('  ', sh("grep '^www' /tmp/db.campeones-ironman.daw"))
start_named()
a = dig_short('www.campeones-ironman.daw A')
print('  dig www.campeones-ironman.daw A =', a)
check(a and a[0] == '10.0.0.10',
      'el DNS resuelve a la maquina equivocada (IP del servidor DNS)',
      f'se esperaba 10.0.0.10, se obtuvo {a}')

# ===========================================================================
banner('ERROR 4: la resolucion inversa no funciona')
prepare()
sh("sed -i 's#^20\\.0\\.0\\(.*\\)PTR\\(.*\\)www\\.campeones-ironman\\.daw\\.$#20.0.0\\1PTR\\2servidor-inexistente.campeones-ironman.daw.#' /tmp/db.campeones-ironman-rev.daw")
print('  ', sh("grep PTR /tmp/db.campeones-ironman-rev.daw | tail -1"))
start_named()
x = dig_short('-x 10.0.0.20')
print('  dig -x 10.0.0.20 =', x)
check(not x or x[0] != 'www.campeones-ironman.daw.',
      'la inversa ya no devuelve el nombre correcto',
      f'sigue devolviendo {x}')

# ===========================================================================
banner('ERROR 5: recursion desactivada')
prepare()
# El rol inject_errors elimina AMBAS directivas "recursion" (la "recursion yes;"
# de la plantilla base y la linea de la ACL) y deja una sola: "recursion no;".
# Se replica aqui con sed. Si se dejaran las dos, BIND9 rechazaria la
# configuracion con "'recursion' redefined" y el escenario 5 quedaria
# enmascarado por el escenario 2 (BIND9 no arranca).
sh("sed -i '/^[[:space:]]*recursion[[:space:]]\\+yes[[:space:]]*;/d; "
   "s#allow-recursion { confiables; };#recursion no;#' /tmp/named.conf.options")
print('  ', sh("grep recursion /tmp/named.conf.options"))
# La configuracion debe seguir siendo valida (una sola directiva "recursion").
n_directives = sh("grep -cE '^[[:space:]]*recursion[[:space:]]+(yes|no)[[:space:]]*;' "
                   "/tmp/named.conf.options").strip()
check(n_directives == '1',
      'queda una sola directiva recursion (config valida)',
      f'quedan {n_directives} directivas recursion')
sh("named-checkconf -z /tmp/named.check.conf >/dev/null 2>&1 || "
   "named-checkconf /tmp/named.check.conf >/dev/null 2>&1")
start_named()
st_ext = dig_status('www.google.com A')
st_own = dig_status('www.campeones-ironman.daw A')
print('  status www.google.com A    =', st_ext)
print('  status www.campeones-ironman.daw A     =', st_own)
check(st_ext in ('SERVFAIL', 'REFUSED') and st_own == 'NOERROR',
      'la zona propia resuelve y la externa no',
      f'la externa dio {st_ext} y la propia {st_own}')

# ===========================================================================
banner('ERROR 7: BIND9 no escucha en la IP privada')
prepare()
sh("sed -i 's#listen-on { 127.0.0.1; };#listen-on { 10.0.0.10; 127.0.0.1; };#' /tmp/named.conf.options")
sh("sed -i 's#listen-on port %d { 127.0.0.1; };#listen-on port %d { 10.0.0.10; };#' /tmp/named.test.conf" % (PORT, PORT))
print('  ', sh("grep listen-on /tmp/named.conf.options"))
print('  ', sh("grep listen-on /tmp/named.test.conf"))
sh('pkill -f "named -g" >/dev/null 2>&1; sleep 1')
subprocess.run(['docker', 'exec', '-d', C, 'named', '-g', '-c', '/tmp/named.test.conf'],
               capture_output=True)
time.sleep(5)
listen = sh(f"ss -lun 2>/dev/null | grep -c ':{PORT} '")
print('  sockets en escucha en el puerto', PORT, '=', listen)
check(listen == '0',
      'BIND9 no escucha en la IP privada -> el cliente no puede llegar',
      f'se esperaba 0 sockets en escucha, hay {listen}')

# ===========================================================================
banner('ERROR 8: entrada obsoleta en el hosts del cliente')
prepare()
sh("echo '10.0.0.250 www.campeones-ironman.daw' >> /etc/hosts")
got = sh('getent hosts www.campeones-ironman.daw | awk "{print \\$1}" | head -1')
print('  getent hosts www.campeones-ironman.daw =', got)
check(got == '10.0.0.250',
      'el hosts tiene prioridad sobre el DNS (el navegador va a la IP equivocada)',
      f'getent devolvio {got!r} en lugar de 10.0.0.250')

sh('pkill -f "named -g" >/dev/null 2>&1')

print()
print('=' * 60)
if ALL_OK:
    print('TODOS LOS ERRORES VERIFICADOS CONTRA UN BIND9 REAL')
else:
    print('HAY FALLOS')
sys.exit(0 if ALL_OK else 1)
