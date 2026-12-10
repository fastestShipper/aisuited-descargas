#!/bin/sh
# Genera lite.sh y lite.ps1 (aiSuited Lite) a partir de install.sh e install.ps1.
# Solo cambia la línea de la edición; las pruebas comprueban que estén al día.
# Uso: sh generar-lite.sh
set -eu
cd "$(dirname "$0")"
sed 's/^EDICION="aisuited"$/EDICION="lite"/' install.sh > lite.sh
sed "s/^    \$edicion = 'aisuited'\$/    \$edicion = 'lite'/" install.ps1 > lite.ps1
chmod 755 lite.sh
[ "$(diff install.sh lite.sh | grep -c '^[<>]')" -eq 2 ] || { echo "lite.sh: se esperaba un solo cambio" >&2; exit 1; }
[ "$(diff install.ps1 lite.ps1 | grep -c '^[<>]')" -eq 2 ] || { echo "lite.ps1: se esperaba un solo cambio" >&2; exit 1; }
echo "lite.sh y lite.ps1 al día."
