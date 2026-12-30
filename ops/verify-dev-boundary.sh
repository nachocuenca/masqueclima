#!/usr/bin/env bash
# Solo GET. La raíz y robots son públicos. No seguir redirecciones.
set -euo pipefail
base='https://dev.masqueclima.es'
dev_request() {
  curl -q --noproxy '*' --proto '=https' --connect-timeout 5 --max-time 12 -sS "$@"
}
test "$(dev_request -o /dev/null -w '%{http_code} %{redirect_url}' "$base/")" = "301 $base/es/"
dev_request --fail "$base/robots.txt" | grep -qi 'Disallow: /'
for path in /es/ /en/ /de/ /nl/ /ru/ /no/ /sitemap.xml /assets/css/styles.css /assets/js/main.js /assets/img/hero.mp4; do
  code="$(dev_request --max-filesize 1048576 -o /dev/null -w '%{http_code}' "$base$path")"
  if [ "$code" != '401' ]; then
    echo "La protección pública de $path requiere revisión (HTTP $code)." >&2
    exit 1
  fi
done
echo 'Acceso público de pruebas restringido. No se ha comprobado el contenido privado.'
