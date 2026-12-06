#!/bin/bash
# Staging-only backend restart after UOM cutover. Never touches production unit.
set -euo pipefail
CUR=$(readlink -f /srv/invify/staging/current)
echo "CUR=${CUR}"
case "${CUR}" in
  /srv/invify/staging/releases/*-uom-phase-a) ;;
  *) echo "ERROR: current is not a uom-phase-a release" >&2; exit 1 ;;
esac
test -f "${CUR}/backend/dist/services/uom/uom.service.js"
systemctl restart invify-staging-backend.service
for i in 1 2 3 4 5 6 7 8 9 10; do
  CODE=$(curl -sS -m 3 -o /dev/null -w '%{http_code}' http://127.0.0.1:3004/livez 2>/dev/null || printf '000')
  if [ "${CODE}" = "200" ]; then
    echo "livez_ok attempt=${i}"
    break
  fi
  sleep 1
done
curl -fsS -m 5 -o /dev/null http://127.0.0.1:3004/livez
curl -fsS -m 5 -o /dev/null http://127.0.0.1:3004/readyz
curl -fsS -m 5 -o /dev/null http://127.0.0.1:3005/livez
echo "prod_livez_ok"
PID=$(systemctl show -p MainPID --value invify-staging-backend.service)
echo "RUNNING_PID=${PID}"
echo "RUNNING_CWD=$(readlink -f /proc/${PID}/cwd 2>/dev/null || echo unknown)"
# Auth-gated UOM route must not 404
UOM=$(curl -sS -m 8 -o /tmp/uom_probe.txt -w '%{http_code}' http://127.0.0.1:3004/api/inventory/uom/settings || true)
echo "uom_settings_http=${UOM}"
head -c 200 /tmp/uom_probe.txt; echo
test "${UOM}" = "401"
echo "UOM_RESTART_OK"
