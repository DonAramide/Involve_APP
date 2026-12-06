#!/bin/bash
# Staging-only UOM Phase A cutover (backend + admin). Does not touch production.
set -euo pipefail
REL_NAME=$(tr -d '\r\n' </tmp/UOM_RELEASE_NAME.txt)
REL="/srv/invify/staging/releases/${REL_NAME}"
PREV=$(readlink -f /srv/invify/staging/current)
PROD=$(readlink -f /srv/invify/current/production 2>/dev/null || true)
echo "PREV=${PREV}"
echo "REL=${REL}"
echo "PROD=${PROD}"
case "${REL}" in
  /srv/invify/staging/releases/*) ;;
  *) echo "ERROR: bad release path" >&2; exit 1 ;;
esac
case "${REL_NAME}" in
  *-uom-phase-a) ;;
  *) echo "ERROR: unexpected release name" >&2; exit 1 ;;
esac
test -f /tmp/uom_backend.tgz
test -f /tmp/uom_admin.tgz
mkdir -p "${REL}/backend" "${REL}/admin"
tar -xzf /tmp/uom_backend.tgz -C "${REL}/backend"
tar -xzf /tmp/uom_admin.tgz -C "${REL}/admin"
test -f "${REL}/backend/dist/app.js"
test -f "${REL}/backend/dist/services/uom/uom.service.js"
test -f "${REL}/backend/dist/routes/inventory.routes.js"
test -f "${REL}/admin/index.html"
grep -q "uom/settings" "${REL}/backend/dist/routes/inventory.routes.js"
grep -q "UomService\|SupabaseUomStore\|getSettings" "${REL}/backend/dist/services/uom/uom.service.js"
grep -Ril -E 'units-of-measurement|getUomSettings|UnitsOfMeasurement' "${REL}/admin" >/dev/null
if grep -R "jjixrywfnaijvahmvcwj" "${REL}/admin" >/dev/null 2>&1; then
  echo "ERROR: production supabase project id in admin bundle" >&2
  exit 1
fi
cd "${REL}/backend"
npm ci --omit=dev
test -d node_modules/@supabase/supabase-js
APP_JS=$(sha256sum "${REL}/backend/dist/app.js" | awk '{print $1}')
ADMIN_IDX=$(sha256sum "${REL}/admin/index.html" | awk '{print $1}')
BE_TGZ=$(sha256sum /tmp/uom_backend.tgz | awk '{print $1}')
AD_TGZ=$(sha256sum /tmp/uom_admin.tgz | awk '{print $1}')
cat > "${REL}/MANIFEST" <<EOF
feature=uom-phase-a
prev_staging_release=${PREV}
built_at_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)
scope=backend-and-admin
mode=B
backend_app_js_sha256=${APP_JS}
admin_index_html_sha256=${ADMIN_IDX}
backend_tgz_sha256=${BE_TGZ}
admin_tgz_sha256=${AD_TGZ}
migration=20261206000000_uom_measurement_catalog_phase_a.sql (owner-applied in Supabase before deploy)
prohibited=no_production_touch,no_new_migration_apply_here
production_path_at_deploy=${PROD}
EOF
cat "${REL}/MANIFEST"
curl -fsS -m 5 -o /dev/null http://127.0.0.1:3004/livez
curl -fsS -m 5 -o /dev/null http://127.0.0.1:3005/livez
ln -sfn "${PREV}" /srv/invify/staging/previous
ln -sfn "${REL}" /srv/invify/staging/current.new
mv -T /srv/invify/staging/current.new /srv/invify/staging/current
echo "CURRENT_AFTER=$(readlink -f /srv/invify/staging/current)"
echo "STAGED_PENDING_RESTART"
