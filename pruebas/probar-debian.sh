#!/usr/bin/env bash
# Prueba install.sh y lite.sh con el /bin/sh real de Debian (dash) dentro de un contenedor, sin red
# hacia fuera salvo para bajar la imagen y curl. Uso: pruebas/probar-debian.sh [binario-real] [binario-real-lite]
# IMAGEN=docker.io/library/fedora:latest pruebas/probar-debian.sh  prueba otra distribución (apt o dnf).
# MOTOR=docker usa docker en vez de podman.
set -eu
aqui=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
real=${1:-}; real_lite=${2:-}
if [ -n "$real" ]; then cp "$real" "$work/aiSuited-linux-x86_64"; else printf '#!/bin/sh\necho prueba\n' > "$work/aiSuited-linux-x86_64"; fi
if [ -n "$real_lite" ]; then cp "$real_lite" "$work/aiSuited-Lite-linux-x86_64"; else printf '#!/bin/sh\necho prueba lite\n' > "$work/aiSuited-Lite-linux-x86_64"; fi
printf 'icono' > "$work/aiSuited-icon.png"; printf 'icono lite' > "$work/aiSuited-Lite-icon.png"
cp "$aqui/install.sh" "$aqui/lite.sh" "$work/"
( cd "$work" && sha256sum aiSuited-linux-x86_64 aiSuited-Lite-linux-x86_64 aiSuited-icon.png aiSuited-Lite-icon.png > SHA256SUMS )
chmod -R a+rX "$work"
"${MOTOR:-podman}" run --rm -v "$work:/fix:ro,Z" "${IMAGEN:-docker.io/library/debian:stable-slim}" sh -c '
  set -eu
  if command -v apt-get >/dev/null; then apt-get update -qq >/dev/null && apt-get install -y -qq curl >/dev/null
  elif command -v dnf >/dev/null; then command -v curl >/dev/null || dnf install -y -q curl >/dev/null; fi
  head -n 2 /etc/os-release; ls -l /bin/sh
  export HOME=/root AISUITED_BASE_URL=file:///fix
  AISUITED_MANIFEST_SHA256=$(sha256sum /fix/SHA256SUMS | cut -d" " -f1)
  export AISUITED_MANIFEST_SHA256
  sh /fix/install.sh
  sh /fix/lite.sh
  echo "--- programas instalados:"; ls -l /root/.local/bin/aisuited /root/.local/bin/aisuited-lite
  mismo() { [ "$(sha256sum < "$1")" = "$(sha256sum < "$2")" ] || { echo "distinto: $2" >&2; exit 1; }; }
  mismo /fix/aiSuited-linux-x86_64 /root/.local/bin/aisuited
  mismo /fix/aiSuited-Lite-linux-x86_64 /root/.local/bin/aisuited-lite
  echo "--- entradas de menu:"; cat /root/.local/share/applications/aisuited.desktop /root/.local/share/applications/aisuited-lite.desktop
  sh /fix/lite.sh --desinstalar
  test ! -e /root/.local/bin/aisuited-lite && test -x /root/.local/bin/aisuited
  sh /fix/install.sh --desinstalar
  test ! -e /root/.local/bin/aisuited && echo "desinstalado ok"
'
