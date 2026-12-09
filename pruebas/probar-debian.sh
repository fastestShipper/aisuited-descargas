#!/usr/bin/env bash
# Prueba install.sh con el /bin/sh real de Debian (dash) dentro de un contenedor, sin red hacia fuera
# salvo para bajar la imagen y curl. Uso: pruebas/probar-debian.sh [binario-real]
set -eu
aqui=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
real=${1:-}
if [ -n "$real" ]; then cp "$real" "$work/aiSuited-linux-x86_64"; else printf '#!/bin/sh\necho prueba\n' > "$work/aiSuited-linux-x86_64"; fi
printf 'icono' > "$work/aiSuited-icon.png"
cp "$aqui/install.sh" "$work/install.sh"
( cd "$work" && sha256sum aiSuited-linux-x86_64 aiSuited-icon.png > SHA256SUMS )
chmod -R a+rX "$work"
podman run --rm -v "$work:/fix:ro,Z" docker.io/library/debian:stable-slim bash -c '
  set -eu
  apt-get update -qq >/dev/null && apt-get install -y -qq curl >/dev/null
  ls -l /bin/sh
  export HOME=/root AISUITED_BASE_URL=file:///fix
  sh /fix/install.sh
  echo "--- binario instalado:"; ls -l /root/.local/bin/aisuited
  echo "--- entrada de menu:"; cat /root/.local/share/applications/aisuited.desktop
  sh /fix/install.sh --desinstalar
  test ! -e /root/.local/bin/aisuited && echo "desinstalado ok"
'
