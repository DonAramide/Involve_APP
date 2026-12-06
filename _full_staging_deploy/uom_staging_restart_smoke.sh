#!/bin/bash
# Staging-only restart + smoke. Uses passwordless systemctl for staging unit only.
set -euo pipefail
CUR=$(readlink -f /srv/invify/staging/current)
echo "CUR=${CUR}"
case "${CUR}" in
  /srv/invify/staging/releases/*-uom-phase-a) ;;
  *) echo "ERROR: current is not a uom-phase-a release" >&2; exit 1 ;;
esac
test -f "${CUR}/backend/dist/services/uom/uom.service.js"
test -f "${CUR}/backend/dist/routes/inventory.routes.js"
grep -E 'uom' "${CUR}/backend/dist/routes/inventory.routes.js" | head -5 || true
ls "${CUR}/admin/assets" | grep -i uom | head -10 || true
echo "RESTART_BEGIN"
sudo -n /usr/bin/systemctl restart invify-staging-backend.service
echo "RESTART_ISSUED"
for i in 1 2 3 4 5 6 7 8 9 10 12 15 20 25 30; do
  CODE=$(curl -sS -m 3 -o /dev/null -w '%{http_code}' http://127.0.0.1:3004/livez 2>/dev/null || printf '000')
  echo "livez_attempt=${i} code=${CODE}"
  if [ "${CODE}" = "200" ]; then
    break
  fi
  sleep 1
done
curl -fsS -m 8 -o /dev/null http://127.0.0.1:3004/livez
curl -fsS -m 8 -o /dev/null http://127.0.0.1:3004/readyz
curl -fsS -m 8 -o /dev/null http://127.0.0.1:3005/livez
echo "prod_livez_ok"
STATE=$(sudo -n /usr/bin/systemctl is-active invify-staging-backend.service || true)
echo "STATE=${STATE}"
PID=$(systemctl show -p MainPID --value invify-staging-backend.service)
echo "RUNNING_PID=${PID}"
echo "RUNNING_CWD=$(readlink -f /proc/${PID}/cwd 2>/dev/null || echo unknown)"
UOM=$(curl -sS -m 8 -o /tmp/uom_probe.txt -w '%{http_code}' http://127.0.0.1:3004/api/inventory/uom/settings || true)
echo "uom_settings_http=${UOM}"
head -c 200 /tmp/uom_probe.txt; echo
test "${UOM}" = "401"
EXT=$(curl -sS -m 10 -o /tmp/uom_ext.txt -w '%{http_code}' https://staging.invify.org/api/inventory/uom/settings || true)
echo "ext_uom_settings_http=${EXT}"
head -c 200 /tmp/uom_ext.txt; echo
test "${EXT}" = "401"
ADMIN_ASSET=$(curl -sS -m 10 https://staging.invify.org/ | grep -oE 'assets/[A-Za-z0-9._-]+\.(js|css)' | head -3 | tr '\n' ' ')
echo "admin_assets=${ADMIN_ASSET}"
PROD_CUR=$(readlink -f /srv/invify/releases/current 2>/dev/null || true)
if [ -z "${PROD_CUR}" ]; then
  PROD_CUR=$(readlink -f /srv/invify/current 2>/dev/null || echo unknown)
fi
echo "PROD_CUR=${PROD_CUR}"
echo "PREV=$(readlink -f /srv/invify/staging/previous 2>/dev/null || echo none)"
echo "UOM_RESTART_OK"
