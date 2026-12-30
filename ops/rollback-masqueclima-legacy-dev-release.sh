#!/usr/bin/env bash
set -euo pipefail
OPS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
test -r "${OPS_DIR}/verify-dev-boundary.sh"

APP_NAME="masqueclima-legacy-dev"
APP_DIR="${APP_DIR:-/srv/apps/${APP_NAME}}"
TARGET_RELEASE="${1:-}"

if [ -z "${TARGET_RELEASE}" ]; then
  echo "Usage: $0 <release-timestamp|absolute-release-path>" >&2
  echo "Available releases:" >&2
  ls -1 "${APP_DIR}/releases" >&2
  exit 2
fi

if [[ "${TARGET_RELEASE}" = /* ]]; then
  release_dir="${TARGET_RELEASE}"
else
  release_dir="${APP_DIR}/releases/${TARGET_RELEASE}"
fi

if [ ! -d "${release_dir}/public" ]; then
  echo "Invalid release: ${release_dir}" >&2
  exit 1
fi

if [[ "$(realpath -m -- "${APP_DIR}")" != "/srv/apps/masqueclima-legacy-dev" ]]; then
  echo "El destino debe ser el entorno de pruebas." >&2
  exit 1
fi
release_dir="$(realpath -e -- "${release_dir}")"
[[ "$release_dir" == "${APP_DIR%/}/releases/"* ]] || exit 1
bash "${OPS_DIR}/verify-dev-boundary.sh"

ln -sfn "${release_dir}" "${APP_DIR}/current"

sudo nginx -t
sudo systemctl reload nginx

# La validación funcional se completa desde el PC privado. Esta prueba solo
# verifica el perímetro y el contrato de reenvío del servidor.
bash "${OPS_DIR}/verify-dev-boundary.sh"
echo "Pendiente de validación desde el equipo autorizado: ops/verify-dev-private.ps1"

echo "Rolled back ${APP_NAME} to ${release_dir}"
