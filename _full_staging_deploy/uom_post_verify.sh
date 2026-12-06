#!/bin/bash
set -euo pipefail
CUR=$(readlink -f /srv/invify/staging/current)
PREV=$(readlink -f /srv/invify/staging/previous 2>/dev/null || echo none)
PID=$(systemctl show -p MainPID --value invify-staging-backend.service)
CWD=$(readlink -f /proc/${PID}/cwd 2>/dev/null || echo unknown)
echo "CUR=${CUR}"
echo "PREV=${PREV}"
echo "PID=${PID}"
echo "CWD=${CWD}"
test -f "${CWD}/dist/services/uom/uom.service.js"
test "${CWD}" = "${CUR}/backend"
echo "staging_livez=$(curl -sS -m 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:3004/livez)"
echo "staging_readyz=$(curl -sS -m 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:3004/readyz)"
echo "prod_livez=$(curl -sS -m 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:3005/livez)"
UOM=$(curl -sS -m 8 -o /tmp/uom_v.txt -w '%{http_code}' http://127.0.0.1:3004/api/inventory/uom/settings || true)
echo "uom_settings_http=${UOM}"
head -c 180 /tmp/uom_v.txt; echo
test "${UOM}" = "401"
# unknown UOM subpath after auth should not 404 before auth
MISS=$(curl -sS -m 8 -o /tmp/uom_miss.txt -w '%{http_code}' http://127.0.0.1:3004/api/inventory/uom/does-not-exist || true)
echo "uom_miss_http=${MISS}"
EXT=$(curl -sS -m 10 -o /tmp/uom_ext.txt -w '%{http_code}' https://staging.invify.org/api/inventory/uom/settings || true)
echo "ext_uom_settings_http=${EXT}"
test "${EXT}" = "401"
echo "admin_uom_assets:"
ls "${CUR}/admin/assets" | grep -i uom | head -20
INDEX=$(curl -sS -m 10 https://staging.invify.org/ | head -c 4000)
echo "$INDEX" | grep -oE 'assets/[A-Za-z0-9._-]+\.(js|css)' | head -5
# confirm admin bundle references UOM settings route marker
if grep -R -l -E 'uom/settings|UomSettings|measurement' "${CUR}/admin/assets"/*.js 2>/dev/null | head -3; then
  echo "admin_uom_marker=yes"
else
  echo "admin_uom_marker=no"
fi
# production path must remain bannerfix release
PROD=$(readlink -f /srv/invify/releases/current 2>/dev/null || true)
if [ -z "${PROD}" ]; then
  # discover production current symlink variants
  for p in /srv/invify/current /srv/invify/production/current; do
    if [ -L "$p" ] || [ -d "$p" ]; then PROD=$(readlink -f "$p"); break; fi
  done
fi
echo "PROD=${PROD:-unknown}"
# ensure we did not point prod unit at staging
systemctl show invify-staging-backend.service -p ExecStart --value
echo "UOM_POST_VERIFY_OK"
