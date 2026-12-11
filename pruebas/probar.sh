#!/usr/bin/env bash
# Pruebas de install.sh y lite.sh contra un release de mentira servido en 127.0.0.1.
# No toca tu HOME real ni la red.
# Uso:  pruebas/probar.sh [binario-real] [binario-real-lite]
#       EDICION_PRUEBA=lite pruebas/probar.sh [binario-real-lite]   (solo una edición)
set -u
aqui=$(cd "$(dirname "$0")/.." && pwd)
if [ -z "${EDICION_PRUEBA:-}" ]; then
    # Las dos ediciones, una tras otra, y después la convivencia y los archivos generados.
    EDICION_PRUEBA=aisuited "$0" "${1:-}"; r1=$?
    EDICION_PRUEBA=lite "$0" "${2:-}"; r2=$?
    EDICION_PRUEBA=juntas "$0"; r3=$?
    [ $r1 -eq 0 ] && [ $r2 -eq 0 ] && [ $r3 -eq 0 ]; exit
fi
if [ "$EDICION_PRUEBA" = juntas ]; then
    work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
    ok=0; mal=0
    check() { local d=$1; shift; if "$@" >/dev/null 2>&1; then echo "  ok   $d"; ok=$((ok+1)); else echo "  MAL  $d"; mal=$((mal+1)); fi; }
    echo "== aiSuited y aiSuited Lite juntas"
    cp "$aqui/install.sh" "$aqui/install.ps1" "$aqui/lite.sh" "$aqui/lite.ps1" "$aqui/generar-lite.sh" "$work/"
    sh "$work/generar-lite.sh" >/dev/null
    check "lite.sh está al día con install.sh (generar-lite.sh)" cmp -s "$work/lite.sh" "$aqui/lite.sh"
    check "lite.ps1 está al día con install.ps1 (generar-lite.sh)" cmp -s "$work/lite.ps1" "$aqui/lite.ps1"
    rel="$work/release"; mkdir -p "$rel"
    printf '#!/bin/sh\necho normal\n' > "$rel/aiSuited-linux-x86_64"; printf '#!/bin/sh\necho lite\n' > "$rel/aiSuited-Lite-linux-x86_64"
    printf 'png' > "$rel/aiSuited-icon.png"; printf 'png-lite' > "$rel/aiSuited-Lite-icon.png"
    ( cd "$rel" && sha256sum aiSuited-linux-x86_64 aiSuited-Lite-linux-x86_64 aiSuited-icon.png aiSuited-Lite-icon.png > SHA256SUMS )
    pin=$(sha256sum "$rel/SHA256SUMS" | cut -d" " -f1)
    h="$work/home"; mkdir -p "$h"
    env -i HOME="$h" PATH="$PATH" AISUITED_MANIFEST_SHA256="$pin" AISUITED_BASE_URL="file://$rel" sh "$aqui/install.sh" >/dev/null 2>&1
    env -i HOME="$h" PATH="$PATH" AISUITED_MANIFEST_SHA256="$pin" AISUITED_BASE_URL="file://$rel" sh "$aqui/lite.sh" >"$work/out" 2>&1
    check "conviven los dos programas" bash -c "[ \"\$('$h/.local/bin/aisuited')\" = normal ] && [ \"\$('$h/.local/bin/aisuited-lite')\" = lite ]"
    check "dos entradas de menú con su nombre" bash -c "grep -qx 'Name=aiSuited' '$h/.local/share/applications/aisuited.desktop' && grep -qx 'Name=aiSuited Lite' '$h/.local/share/applications/aisuited-lite.desktop'"
    check "dos iconos distintos" bash -c "[ \"\$(cat '$h/.local/share/icons/hicolor/512x512/apps/aisuited-lite.png')\" = png-lite ] && [ \"\$(cat '$h/.local/share/icons/hicolor/512x512/apps/aisuited.png')\" = png ]"
    check "Lite dice su nombre" grep -q "aiSuited Lite quedó instalado" "$work/out"
    env -i HOME="$h" PATH="$PATH" sh "$aqui/lite.sh" --desinstalar >/dev/null 2>&1
    check "quitar Lite deja aiSuited" bash -c "[ ! -e '$h/.local/bin/aisuited-lite' ] && [ ! -e '$h/.local/share/applications/aisuited-lite.desktop' ] && [ -x '$h/.local/bin/aisuited' ] && [ -e '$h/.local/share/applications/aisuited.desktop' ]"
    echo; echo "Resultado: $ok bien, $mal mal"; [ "$mal" -eq 0 ]; exit
fi
if [ "$EDICION_PRUEBA" = lite ]; then
    GUION=lite.sh; APP=aisuited-lite; BIN=aiSuited-Lite-linux-x86_64; ICON=aiSuited-Lite-icon.png; NOMBRE="aiSuited Lite"
else
    GUION=install.sh; APP=aisuited; BIN=aiSuited-linux-x86_64; ICON=aiSuited-icon.png; NOMBRE="aiSuited"
fi
echo "== $NOMBRE ($GUION)"
real=${1:-}
work=$(mktemp -d)
srv=""
cleanup() { [ -z "$srv" ] || kill "$srv" 2>/dev/null; rm -rf "$work"; }
trap cleanup EXIT

rel="$work/release"; mkdir -p "$rel" "$work/shim" "$work/tmp"
if [ -n "$real" ]; then cp "$real" "$rel/$BIN"
else printf '#!/bin/sh\necho aiSuited de prueba\n' > "$rel/$BIN"; fi
chmod 755 "$rel/$BIN"
python3 -I - "$rel/$ICON" <<'PY'
import sys, struct, zlib
def chunk(t, d): c = struct.pack('>I', len(d)) + t + d; return c + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
raw = b''.join(b'\0' + b'\x20\x40\x80\xff' * 8 for _ in range(8))
open(sys.argv[1], 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 8, 8, 8, 6, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
PY
cp "$aqui/$GUION" "$rel/$GUION"
( cd "$rel" && sha256sum $BIN $ICON > SHA256SUMS )

pin=$(sha256sum "$rel/SHA256SUMS" | cut -d" " -f1)
port=$(python3 -I -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')
python3 -I -m http.server "$port" --bind 127.0.0.1 --directory "$rel" >/dev/null 2>&1 & srv=$!
url="http://127.0.0.1:$port"
for _ in $(seq 50); do curl -fs "$url/SHA256SUMS" >/dev/null 2>&1 && break; sleep 0.1; done

ok=0; mal=0
check() { # check "descripción" comando...
    local d=$1; shift
    if "$@" >/dev/null 2>&1; then echo "  ok   $d"; ok=$((ok+1)); else echo "  MAL  $d"; mal=$((mal+1)); fi
}
nuevo_home() { h="$work/h$RANDOM"; mkdir -p "$h"; echo "$h"; }
instalar() { # instalar HOME [args de sh]  (salida en $work/out)
    local h=$1; shift
    curl -fsSL "$url/$GUION" | env -i HOME="$h" TMPDIR="$work/tmp" PATH="${PATHX:-$PATH}" AISUITED_MANIFEST_SHA256="$pin" AISUITED_BASE_URL="$url" sh -s -- "$@" >"$work/out" 2>&1
}

echo "1. Instalación normal (curl | sh)"
h=$(nuevo_home); instalar "$h"; rc=$?
check "termina con código 0" test $rc -eq 0
check "el programa es idéntico al publicado" cmp -s "$h/.local/bin/$APP" "$rel/$BIN"
check "el programa es ejecutable" test -x "$h/.local/bin/$APP"
check "hay icono" test -s "$h/.local/share/icons/hicolor/512x512/apps/$APP.png"
check "la entrada del menú es válida" desktop-file-validate "$h/.local/share/applications/$APP.desktop"
check "avisa que quedó instalado con su nombre" grep -q "$NOMBRE quedó instalado" "$work/out"
check "no deja carpetas temporales" test -z "$(ls -A "$work/tmp")"
[ -n "$real" ] && check "con el binario real no faltan librerías" bash -c "! grep -q 'faltan' '$work/out'"

echo "2. Reinstalar encima (actualizar)"
printf 'viejo' > "$h/.local/bin/$APP"
instalar "$h"; check "reinstala y reemplaza" cmp -s "$h/.local/bin/$APP" "$rel/$BIN"

echo "3. Suma alterada: no instala nada"
cp "$rel/SHA256SUMS" "$work/SHA256SUMS.bak"
sed -i 's/^./0/' "$rel/SHA256SUMS"
h2=$(nuevo_home); instalar "$h2"; rc=$?
check "falla (código distinto de 0)" test $rc -ne 0
check "avisa que no coincide" grep -q "no coincide" "$work/out"
check "no deja el programa" test ! -e "$h2/.local/bin/$APP"
check "no deja entrada de menú" test ! -e "$h2/.local/share/applications/$APP.desktop"
cp "$work/SHA256SUMS.bak" "$rel/SHA256SUMS"

# El espejo cambia el archivo y recalcula su manifiesto. La huella elegida
# al preparar la prueba sigue siendo la original.
cp "$rel/$BIN" "$work/original-bin"
printf 'paquete de otra compilación' > "$rel/$BIN"
(cd "$rel" && sha256sum "$BIN" "$ICON" > SHA256SUMS)
h_alterado=$(nuevo_home); instalar "$h_alterado"; rc=$?
check "rechaza otro paquete aun con sumas coherentes" test $rc -ne 0
check "conserva el destino sin instalar" test ! -f "$h_alterado/.local/bin/$APP"
mv "$work/original-bin" "$rel/$BIN"
cp "$work/SHA256SUMS.bak" "$rel/SHA256SUMS"

echo "4. Archivo que falta en el servidor"
mv "$rel/$BIN" "$work/guardado"
h3=$(nuevo_home); instalar "$h3"; rc=$?
check "falla (código distinto de 0)" test $rc -ne 0
check "no deja el programa" test ! -e "$h3/.local/bin/$APP"
mv "$work/guardado" "$rel/$BIN"

echo "5. Sistemas no admitidos"
printf '#!/bin/sh\n[ "$1" = "-s" ] && echo Darwin || echo arm64\n' > "$work/shim/uname"; chmod +x "$work/shim/uname"
h4=$(nuevo_home); PATHX="$work/shim:$PATH" instalar "$h4"; rc=$?
check "Mac: falla y lo dice" bash -c "[ $rc -ne 0 ] && grep -q 'Mac' '$work/out'"
printf '#!/bin/sh\n[ "$1" = "-s" ] && echo Linux || echo aarch64\n' > "$work/shim/uname"
PATHX="$work/shim:$PATH" instalar "$h4"; rc=$?
check "ARM: falla y lo dice" bash -c "[ $rc -ne 0 ] && grep -q 'x86-64' '$work/out'"
rm "$work/shim/uname"

echo "6. Faltan librerías del sistema (ldd de mentira)"
printf '#!/bin/sh\necho "\tlibwebkit2gtk-4.1.so.0 => not found"\n' > "$work/shim/ldd"; chmod +x "$work/shim/ldd"
h5=$(nuevo_home); PATHX="$work/shim:$PATH" instalar "$h5"; rc=$?
check "instala igual" test $rc -eq 0
check "avisa qué librería falta" grep -q "libwebkit2gtk-4.1.so.0" "$work/out"
check "da el comando para instalarla" grep -q -E "pacman|apt install|dnf install|zypper|gestor de paquetes" "$work/out"
rm "$work/shim/ldd"

echo "7. Versión no válida"
curl -fsSL "$url/$GUION" | env -i HOME="$(nuevo_home)" PATH="$PATH" AISUITED_VERSION='1;touch /tmp/x' sh >"$work/out" 2>&1; rc=$?
check "rechaza la versión" test $rc -ne 0
check "no ejecutó nada de la versión" test ! -e /tmp/x

echo "8. Opción desconocida"
instalar "$(nuevo_home)" --otra; check "falla" test $? -ne 0

echo "9. Desinstalar"
instalar "$h" --desinstalar
check "quita programa, menú e icono" bash -c "[ ! -e '$h/.local/bin/$APP' ] && [ ! -e '$h/.local/share/applications/$APP.desktop' ] && [ ! -e '$h/.local/share/icons/hicolor/512x512/apps/$APP.png' ]"

echo "10. Otros intérpretes"
for sh in bash dash busybox; do
    command -v "$sh" >/dev/null 2>&1 || continue
    if [ "$sh" = busybox ]; then cmd="busybox sh"; else cmd=$sh; fi
    hh=$(nuevo_home)
    env -i HOME="$hh" PATH="$PATH" AISUITED_MANIFEST_SHA256="$pin" AISUITED_BASE_URL="$url" $cmd "$aqui/$GUION" >"$work/out" 2>&1
    check "$sh" cmp -s "$hh/.local/bin/$APP" "$rel/$BIN"
done

echo; echo "Resultado: $ok bien, $mal mal"
[ "$mal" -eq 0 ]
