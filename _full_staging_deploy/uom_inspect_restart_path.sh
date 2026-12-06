#!/bin/bash
set -euo pipefail
echo "=== start-candidate (redacted) ==="
sed -E 's/=.*/=REDACTED/' /usr/local/bin/invify-staging-backend-start-candidate
echo "=== start (redacted) ==="
sed -E 's/=.*/=REDACTED/' /usr/local/bin/invify-staging-backend-start
echo "=== unit ==="
systemctl show invify-staging-backend.service -p WorkingDirectory -p ExecStart -p MainPID -p FragmentPath -p User -p ActiveEnterTimestamp --no-pager
PID=$(systemctl show -p MainPID --value invify-staging-backend.service)
echo "PID=${PID}"
echo "cwd=$(readlink -f /proc/${PID}/cwd 2>/dev/null || echo unknown)"
echo "exe=$(readlink -f /proc/${PID}/exe 2>/dev/null || echo unknown)"
tr '\0' ' ' < /proc/${PID}/cmdline 2>/dev/null; echo
echo "=== staging current ==="
readlink -f /srv/invify/staging/current
ls -la /srv/invify/staging/current/backend/dist/services/uom/uom.service.js
echo "=== does running tree have uom? ==="
if [ -f "$(readlink -f /proc/${PID}/cwd)/dist/services/uom/uom.service.js" ]; then
  echo "RUNNING_HAS_UOM=yes"
else
  echo "RUNNING_HAS_UOM=no"
  ls "$(readlink -f /proc/${PID}/cwd)/dist/services" 2>/dev/null | head -20 || true
fi
echo "=== nginx staging root ==="
grep -nE 'root |alias |server_name ' /etc/nginx/sites-enabled/invify-staging 2>/dev/null | head -40 || true
echo "=== sudo check ==="
sudo -n /usr/bin/systemctl is-active invify-staging-backend.service 2>&1 || true
sudo -n true 2>&1 || true
echo "=== groups ==="
id
groups
