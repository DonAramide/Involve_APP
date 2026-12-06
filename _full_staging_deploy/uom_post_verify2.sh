#!/bin/bash
set -euo pipefail
CUR=/srv/invify/staging/releases/20261206T1532Z-uom-phase-a
PID=$(systemctl show -p MainPID --value invify-staging-backend.service)
CWD=$(readlink -f /proc/${PID}/cwd)
echo "CUR=$(readlink -f /srv/invify/staging/current)"
echo "PREV=$(readlink -f /srv/invify/staging/previous)"
echo "PID=${PID}"
echo "CWD=${CWD}"
test "${CWD}" = "${CUR}/backend"
test -f "${CWD}/dist/services/uom/uom.service.js"
test -f "${CWD}/dist/controllers/uom.controller.js"
echo "staging_livez=$(curl -sS -m 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:3004/livez)"
echo "staging_readyz=$(curl -sS -m 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:3004/readyz)"
echo "prod_livez=$(curl -sS -m 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:3005/livez)"
UOM=$(curl -sS -m 8 -o /tmp/uom_v.txt -w '%{http_code}' http://127.0.0.1:3004/api/inventory/uom/settings || true)
echo "uom_settings_http=${UOM}"
head -c 180 /tmp/uom_v.txt; echo
test "${UOM}" = "401"
EXT=$(curl -sS -m 10 -o /tmp/uom_ext.txt -w '%{http_code}' https://staging.invify.org/api/inventory/uom/settings || true)
echo "ext_uom_settings_http=${EXT}"
test "${EXT}" = "401"
echo "=== admin UOM page chunks ==="
ls "${CUR}/admin/assets" | grep -iE 'uom|measurement' || true
echo "=== admin marker files ==="
# shellcheck disable=SC2010
MARKER_FILES=$(grep -R -l 'uom/settings' "${CUR}/admin/assets" --include='*.js' 2>/dev/null | head -5 || true)
if [ -z "${MARKER_FILES}" ]; then
  MARKER_FILES=$(grep -R -l 'UomSettings' "${CUR}/admin/assets" --include='*.js' 2>/dev/null | head -5 || true)
fi
if [ -z "${MARKER_FILES}" ]; then
  MARKER_FILES=$(grep -R -l 'catalog.uom' "${CUR}/admin/assets" --include='*.js' 2>/dev/null | head -5 || true)
fi
echo "${MARKER_FILES:-NONE}"
test -n "${MARKER_FILES}"
echo "=== public index assets ==="
curl -sS -m 10 https://staging.invify.org/ | grep -oE 'assets/[A-Za-z0-9._-]+\.(js|css)' | head -8
echo "=== production release present ==="
ls -d /srv/invify/releases/production-20261205T223545Z-81f6137212e6-bannerfix >/dev/null
echo "prod_release_ok"
systemctl list-units --type=service --no-legend 'invify*' | sed 's/  */ /g'
echo "UOM_POST_VERIFY_OK"
