#!/usr/bin/env bash
set -euo pipefail
OPS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# Conservar el verificador de esta revisión aunque el despliegue cambie de rama.
exec 5<"${OPS_DIR}/verify-dev-boundary.sh"

APP_NAME="masqueclima-legacy-dev"
REPO_DIR="${REPO_DIR:-$HOME/repos/masqueclima-legacy-dev}"
APP_DIR="${APP_DIR:-/srv/apps/${APP_NAME}}"
BRANCH="${BRANCH:-production}"
PHP_BIN="${PHP_BIN:-php}"
SKIP_GIT="${SKIP_GIT:-0}"

if [[ "$(realpath -m -- "${APP_DIR}")" != "/srv/apps/masqueclima-legacy-dev" ]]; then
  echo "El destino debe ser el entorno de pruebas." >&2
  exit 1
fi
test -d "${REPO_DIR}"
if [[ "$(realpath -e -- "${REPO_DIR}")" == "$(realpath -m -- "$HOME/repos/masqueclima")" ]]; then
  echo "Se necesita una copia independiente para pruebas." >&2
  exit 1
fi
bash "${OPS_DIR}/verify-dev-boundary.sh"

timestamp="$(date -u +%Y%m%d%H%M%S)"
release_dir="${APP_DIR}/releases/${timestamp}"
shared_dir="${APP_DIR}/shared"

echo "==> Preparing ${APP_NAME} release ${timestamp}"
mkdir -p "${APP_DIR}/releases" "${shared_dir}/logs"

if [ ! -f "${shared_dir}/.env" ]; then
  cat > "${shared_dir}/.env" <<'ENV'
APP_ENV=staging
CONTACT_LOG_DIR=/srv/apps/masqueclima-legacy-dev/shared/logs
SMTP_HOST=masqueclima.es
ENV
fi
chmod 640 "${shared_dir}/.env"
if command -v sudo >/dev/null 2>&1; then
  sudo chgrp www-data "${shared_dir}/.env" "${shared_dir}/logs" || true
  sudo chmod 2775 "${shared_dir}/logs" || true
else
  chmod 775 "${shared_dir}/logs"
fi

cd "${REPO_DIR}"
if [ "${SKIP_GIT}" != "1" ]; then
  git fetch origin
  git checkout "${BRANCH}"
  git pull --ff-only origin "${BRANCH}"
else
  echo "==> SKIP_GIT=1; using current working tree in ${REPO_DIR}"
fi

mkdir -p "${release_dir}"
rsync -a --delete \
  --exclude ".git/" \
  --exclude ".github/" \
  --exclude ".next/" \
  --exclude "node_modules/" \
  --exclude "logs/" \
  --exclude "storage/logs/" \
  --exclude ".env" \
  --exclude "*.tsbuildinfo" \
  ./ "${release_dir}/"

ln -sfn "${shared_dir}/.env" "${release_dir}/.env"
mkdir -p "${release_dir}/storage"
rm -rf "${release_dir}/storage/logs"
ln -sfn "${shared_dir}/logs" "${release_dir}/storage/logs"

echo "==> PHP syntax check"
find "${release_dir}/app" "${release_dir}/views" "${release_dir}/public" "${release_dir}/public_html" \
  -name "*.php" -not -path "*/vendor/*" -print0 | xargs -0 -n1 "${PHP_BIN}" -l >/tmp/${APP_NAME}-php-lint.log

ln -sfn "${release_dir}" "${APP_DIR}/current"

echo "==> Nginx validation and reload"
sudo nginx -t
php_fpm_units="$(systemctl list-units --type=service --all 'php*-fpm.service' --no-legend --no-pager 2>/dev/null | awk '{print $1}')"
if [ -n "${php_fpm_units}" ]; then
  for unit in ${php_fpm_units}; do
    sudo systemctl reload "${unit}"
  done
fi
sudo systemctl reload nginx

# La validación funcional se completa desde el PC privado. Esta prueba solo
# verifica el perímetro y el contrato de reenvío del servidor.
bash -s <&5
exec 5<&-
echo "Pendiente de validación desde el equipo autorizado: ops/verify-dev-private.ps1"

echo "==> Active release: ${release_dir}"
