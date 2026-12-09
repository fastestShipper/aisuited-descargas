#!/usr/bin/env bash
# Pruebas de install.sh contra un release de mentira servido en 127.0.0.1.
# No toca tu HOME real ni la red. Uso:  pruebas/probar.sh [binario-real]
set -u
aqui=$(cd "$(dirname "$0")/.." && pwd)
real=${1:-}
work=$(mktemp -d)
srv=""
cleanup() { [ -z "$srv" ] || kill "$srv" 2>/dev/null; rm -rf "$work"; }
trap cleanup EXIT

rel="$work/release"; mkdir -p "$rel" "$work/shim" "$work/tmp"
if [ -n "$real" ]; then cp "$real" "$rel/aiSuited-linux-x86_64"
else printf '#!/bin/sh\necho aiSuited de prueba\n' > "$rel/aiSuited-linux-x86_64"; fi
chmod 755 "$rel/aiSuited-linux-x86_64"
python3 -I - "$rel/aiSuited-icon.png" <<'PY'
import sys, struct, zlib
def chunk(t, d): c = struct.pack('>I', len(d)) + t + d; return c + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
raw = b''.join(b'\0' + b'\x20\x40\x80\xff' * 8 for _ in range(8))
open(sys.argv[1], 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 8, 8, 8, 6, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
PY
cp "$aqui/install.sh" "$rel/install.sh"
( cd "$rel" && sha256sum aiSuited-linux-x86_64 aiSuited-icon.png > SHA256SUMS )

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
    curl -fsSL "$url/install.sh" | env -i HOME="$h" TMPDIR="$work/tmp" PATH="${PATHX:-$PATH}" AISUITED_BASE_URL="$url" sh -s -- "$@" >"$work/out" 2>&1
}

echo "1. Instalación normal (curl | sh)"
h=$(nuevo_home); instalar "$h"; rc=$?
check "termina con código 0" test $rc -eq 0
check "el programa es idéntico al publicado" cmp -s "$h/.local/bin/aisuited" "$rel/aiSuited-linux-x86_64"
check "el programa es ejecutable" test -x "$h/.local/bin/aisuited"
check "hay icono" test -s "$h/.local/share/icons/hicolor/512x512/apps/aisuited.png"
check "la entrada del menú es válida" desktop-file-validate "$h/.local/share/applications/aisuited.desktop"
check "avisa que quedó instalado" grep -q "quedó instalado" "$work/out"
check "no deja carpetas temporales" test -z "$(ls -A "$work/tmp")"
[ -n "$real" ] && check "con el binario real no faltan librerías" bash -c "! grep -q 'faltan' '$work/out'"

echo "2. Reinstalar encima (actualizar)"
printf 'viejo' > "$h/.local/bin/aisuited"
instalar "$h"; check "reinstala y reemplaza" cmp -s "$h/.local/bin/aisuited" "$rel/aiSuited-linux-x86_64"

echo "3. Suma alterada: no instala nada"
cp "$rel/SHA256SUMS" "$work/SHA256SUMS.bak"
sed -i 's/^./0/' "$rel/SHA256SUMS"
h2=$(nuevo_home); instalar "$h2"; rc=$?
check "falla (código distinto de 0)" test $rc -ne 0
check "avisa que no coincide" grep -q "no coincide" "$work/out"
check "no deja el programa" test ! -e "$h2/.local/bin/aisuited"
check "no deja entrada de menú" test ! -e "$h2/.local/share/applications/aisuited.desktop"
cp "$work/SHA256SUMS.bak" "$rel/SHA256SUMS"

echo "4. Archivo que falta en el servidor"
mv "$rel/aiSuited-linux-x86_64" "$work/guardado"
h3=$(nuevo_home); instalar "$h3"; rc=$?
check "falla (código distinto de 0)" test $rc -ne 0
check "no deja el programa" test ! -e "$h3/.local/bin/aisuited"
mv "$work/guardado" "$rel/aiSuited-linux-x86_64"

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
curl -fsSL "$url/install.sh" | env -i HOME="$(nuevo_home)" PATH="$PATH" AISUITED_VERSION='1;touch /tmp/x' sh >"$work/out" 2>&1; rc=$?
check "rechaza la versión" test $rc -ne 0
check "no ejecutó nada de la versión" test ! -e /tmp/x

echo "8. Opción desconocida"
instalar "$(nuevo_home)" --otra; check "falla" test $? -ne 0

echo "9. Desinstalar"
instalar "$h" --desinstalar
check "quita programa, menú e icono" bash -c "[ ! -e '$h/.local/bin/aisuited' ] && [ ! -e '$h/.local/share/applications/aisuited.desktop' ] && [ ! -e '$h/.local/share/icons/hicolor/512x512/apps/aisuited.png' ]"

echo "10. Otros intérpretes"
for sh in bash dash busybox; do
    command -v "$sh" >/dev/null 2>&1 || continue
    if [ "$sh" = busybox ]; then cmd="busybox sh"; else cmd=$sh; fi
    hh=$(nuevo_home)
    env -i HOME="$hh" PATH="$PATH" AISUITED_BASE_URL="$url" $cmd "$aqui/install.sh" >"$work/out" 2>&1
    check "$sh" cmp -s "$hh/.local/bin/aisuited" "$rel/aiSuited-linux-x86_64"
done

echo; echo "Resultado: $ok bien, $mal mal"
[ "$mal" -eq 0 ]
