#!/bin/bash
# ===========================================================================
# Arranca named en segundo plano dentro del contenedor y espera a que las
# zonas esten REALMENTE cargadas.
#
# No basta con que el proceso exista: BIND9 puede arrancar con una zona
# rechazada (por ejemplo, si el NS no tiene registro A). Por eso se espera
# a que las consultas a las dos zonas respondan.
#
# Uso:  start-named <fichero-de-configuracion>
# ===========================================================================
set -u

CONF="${1:-/tmp/named.test.conf}"
PORT="${TEST_PORT:-5399}"

pkill -f "named -g" >/dev/null 2>&1
sleep 1
rm -f /tmp/named.pid

setsid named -g -c "$CONF" >/tmp/named.log 2>&1 < /dev/null &

for i in $(seq 1 20); do
  DIRECT=$(dig -p "$PORT" @127.0.0.1 campeones-ironman.daw SOA +short 2>/dev/null | head -1)
  REVERSE=$(dig -p "$PORT" @127.0.0.1 10.in-addr.arpa SOA +short 2>/dev/null | head -1)
  if [ -n "$DIRECT" ] && [ -n "$REVERSE" ]; then
    echo READY
    exit 0
  fi
  sleep 1
done

echo NOT_READY
echo "--- zonas cargadas ---"
grep -E "loaded serial|not loaded|failed" /tmp/named.log | tail -5
exit 1
