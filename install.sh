#!/bin/sh
# Instalador de aiSuited para Linux (x86-64).
#
#   aiSuited        curl -fsSL https://aisuited.net/install.sh | sh
#   aiSuited Lite   curl -fsSL https://aisuited.net/lite.sh | sh
#
# aiSuited Lite es la interfaz Ultra Light (sin transparencias ni animaciones) para
# computadoras con pocos recursos. Lee las mismas manos y calcula las mismas stats.
# Las dos se pueden tener instaladas a la vez.
#
# No pide contraseña: instala solo en tu carpeta personal.
#   Programa  ->  ~/.local/bin/aisuited            (Lite: ~/.local/bin/aisuited-lite)
#   Menú      ->  ~/.local/share/applications/aisuited.desktop
# Para quitarlo (tu biblioteca de manos no se toca):
#   curl -fsSL https://aisuited.net/install.sh | sh -s -- --desinstalar
#
# Variables opcionales:
#   AISUITED_VERSION   fija una versión, por ejemplo 0.3.0 (por defecto, la última)
#   AISUITED_BIN_DIR   carpeta del programa (por defecto ~/.local/bin)
#   AISUITED_BASE_URL  carpeta con los archivos de la versión (para pruebas o un espejo)
#
# Los archivos se descargan de https://github.com/fastestShipper/aisuited-descargas/releases
# y se comprueban con su suma SHA-256 antes de instalar nada.
#
# Todo vive dentro de main() para que un guion cortado a medias no ejecute nada.

set -eu

# La única diferencia entre install.sh y lite.sh es esta línea (lite.sh sale de generar-lite.sh).
EDICION="aisuited"

AISUITED_BUILD_VERSION='0.3.2'
AISUITED_BUILD_DIGEST=''
REPO="fastestShipper/aisuited-descargas"
case $EDICION in
    lite) APP="aisuited-lite"; NOMBRE="aiSuited Lite"; GUION="lite.sh"
          ASSET_BIN="aiSuited-Lite-linux-x86_64"; ASSET_ICON="aiSuited-Lite-icon.png" ;;
    *)    APP="aisuited"; NOMBRE="aiSuited"; GUION="install.sh"
          ASSET_BIN="aiSuited-linux-x86_64"; ASSET_ICON="aiSuited-icon.png" ;;
esac

say()  { printf '%s\n' "$*"; }
warn() { printf 'Aviso: %s\n' "$*" >&2; }
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

fetch() { # fetch URL DESTINO
    _url=$1; _out=$2
    if command -v curl >/dev/null 2>&1; then
        case $_url in
            https://*) curl --proto '=https' --tlsv1.2 -fsSL --retry 3 -o "$_out" "$_url" ;;
            *)         curl -fsSL --retry 3 -o "$_out" "$_url" ;;
        esac
    elif command -v wget >/dev/null 2>&1; then
        case $_url in
            https://*) wget -q --https-only -O "$_out" "$_url" ;;
            *)         wget -q -O "$_out" "$_url" ;;
        esac
    else
        fail "hace falta curl o wget para descargar."
    fi
}

sha256_of() { # sha256_of ARCHIVO
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    elif command -v openssl >/dev/null 2>&1; then
        openssl dgst -sha256 "$1" | awk '{print $NF}'
    else
        fail "no hay sha256sum, shasum ni openssl para comprobar la descarga."
    fi
}

expected_sum() { # expected_sum ARCHIVO_SUMAS NOMBRE
    awk -v n="$2" '{ f = $2; sub(/^\*/, "", f); if (f == n) { print tolower($1); exit } }' "$1"
}

verify() { # verify ARCHIVO NOMBRE SUMAS
    _want=$(expected_sum "$3" "$2")
    [ -n "$_want" ] || fail "SHA256SUMS no incluye $2."
    _got=$(sha256_of "$1" | tr 'A-F' 'a-f')
    [ "$_got" = "$_want" ] || fail "la suma de $2 no coincide (esperada $_want, obtenida $_got). No se instaló nada."
}

webkit_hint() {
    _ids=$( . /etc/os-release 2>/dev/null; printf '%s %s' "${ID:-}" "${ID_LIKE:-}" ) || _ids=""
    case " $_ids " in
        *" arch "*)                    say "  sudo pacman -S webkit2gtk-4.1 gtk3" ;;
        *" debian "*|*" ubuntu "*)     say "  sudo apt install libwebkit2gtk-4.1-0 libgtk-3-0" ;;
        *" fedora "*|*" rhel "*)       say "  sudo dnf install webkit2gtk4.1 gtk3" ;;
        *" suse "*|*" opensuse "*)     say "  sudo zypper install libwebkit2gtk-4_1-0 gtk3" ;;
        *)                             say "  instala WebKitGTK 4.1 y GTK 3 con el gestor de paquetes de tu distribución" ;;
    esac
}

uninstall() {
    bin_dir=${AISUITED_BIN_DIR:-${XDG_BIN_HOME:-$HOME/.local/bin}}
    data_dir=${XDG_DATA_HOME:-$HOME/.local/share}
    rm -f "$bin_dir/$APP" \
          "$data_dir/applications/$APP.desktop" \
          "$data_dir/icons/hicolor/512x512/apps/$APP.png"
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$data_dir/applications" >/dev/null 2>&1 || true
    fi
    say "$NOMBRE se quitó de $bin_dir y del menú."
    say "Tus manos y tu biblioteca no se borraron."
}

main() {
    case "${1:-}" in
        "")             ;;
        --desinstalar)  [ -n "${HOME:-}" ] || fail "no está definida la variable HOME."; uninstall; return 0 ;;
        *)              fail "opción desconocida: $1 (la única es --desinstalar)." ;;
    esac

    [ -n "${HOME:-}" ] || fail "no está definida la variable HOME."

    case "$(uname -s)" in
        Linux)  ;;
        Darwin) fail "todavía no hay versión de $NOMBRE para Mac." ;;
        *)      fail "este instalador es para Linux. En Windows usa el comando de PowerShell (irm ... | iex)." ;;
    esac
    case "$(uname -m)" in
        x86_64|amd64) ;;
        *) fail "por ahora $NOMBRE solo existe para Linux x86-64 (tu equipo es $(uname -m))." ;;
    esac

    version=${AISUITED_VERSION:-$AISUITED_BUILD_VERSION}
    version=${version#v}
    case "$version" in
        ""|*[!0-9A-Za-z._-]*) fail "AISUITED_VERSION no es válida." ;;
    esac
    base=${AISUITED_BASE_URL:-https://github.com/$REPO/releases/download/v$version}
    base=${base%/}
    manifest=SHA256SUMS
    if [ -n "${AISUITED_BASE_URL:-}" ] && [ -n "${AISUITED_MANIFEST_SHA256:-}" ]; then
        pin=$AISUITED_MANIFEST_SHA256
    elif [ "$version" = "$AISUITED_BUILD_VERSION" ] && [ -n "$AISUITED_BUILD_DIGEST" ]; then
        manifest=PAQUETES.sha256
        pin=$AISUITED_BUILD_DIGEST
    else
        case "$version" in
            0.3.0) pin=2522e4b9e442178daaa943e9ec75ab056b70436a0976e57e94fc3d1b8467a2e6 ;;
            0.3.1) pin=b1f1bd0558bed532d5c3d39cd5c4c57fc1dc73c89c67ba6de6561dfd916346f2 ;;
            0.3.2) pin=66154501e5765191c144936b180715916301dddd11edef8c34b547415fa71271 ;;
            *) pin= ;;
        esac
    fi

    bin_dir=${AISUITED_BIN_DIR:-${XDG_BIN_HOME:-$HOME/.local/bin}}
    data_dir=${XDG_DATA_HOME:-$HOME/.local/share}

    tmp=$(mktemp -d 2>/dev/null || mktemp -d -t aisuited) || fail "no pude crear una carpeta temporal."
    trap 'rm -rf "$tmp"' EXIT INT TERM HUP

    say "Descargando $NOMBRE..."
    fetch "$base/$manifest" "$tmp/SHA256SUMS" || fail "no pude descargar $base/$manifest"
    if [ -n "$pin" ]; then
        [ "$(sha256_of "$tmp/SHA256SUMS")" = "$pin" ] || fail "la huella del manifiesto no coincide."
    else
        command -v gh >/dev/null || fail "Usa el instalador oficial de esa versión o instala GitHub CLI para verificar su procedencia."
        gh attestation verify "$tmp/SHA256SUMS" -R fastestShipper/aisuited \
            --signer-workflow fastestShipper/aisuited/.github/workflows/version.yml \
            --source-ref "refs/tags/v$version" --deny-self-hosted-runners || fail "procedencia sin confirmar."
    fi
    fetch "$base/$ASSET_BIN" "$tmp/$ASSET_BIN" || fail "no pude descargar $base/$ASSET_BIN"
    verify "$tmp/$ASSET_BIN" "$ASSET_BIN" "$tmp/SHA256SUMS"

    have_icon=0
    if [ -n "$(expected_sum "$tmp/SHA256SUMS" "$ASSET_ICON")" ]; then
        fetch "$base/$ASSET_ICON" "$tmp/$ASSET_ICON" || fail "no pude descargar $base/$ASSET_ICON"
        verify "$tmp/$ASSET_ICON" "$ASSET_ICON" "$tmp/SHA256SUMS"
        have_icon=1
    fi
    say "Descarga comprobada (SHA256)."

    mkdir -p "$bin_dir"
    cp "$tmp/$ASSET_BIN" "$bin_dir/.$APP.nuevo.$$"
    chmod 755 "$bin_dir/.$APP.nuevo.$$"
    mv -f "$bin_dir/.$APP.nuevo.$$" "$bin_dir/$APP"

    icon_line=""
    if [ "$have_icon" = 1 ]; then
        mkdir -p "$data_dir/icons/hicolor/512x512/apps"
        cp "$tmp/$ASSET_ICON" "$data_dir/icons/hicolor/512x512/apps/$APP.png"
        icon_line="Icon=$APP"
    fi

    case $bin_dir in
        *[\"\`\$\\%]*) warn "la ruta $bin_dir tiene caracteres que el menú no admite; no creo la entrada del menú." ;;
        *)
            mkdir -p "$data_dir/applications"
            {
                echo "[Desktop Entry]"
                echo "Type=Application"
                echo "Name=$NOMBRE"
                echo "Comment=Tracker de poker para estudiar tus manos después de jugar"
                echo "Exec=\"$bin_dir/$APP\""
                [ -z "$icon_line" ] || echo "$icon_line"
                echo "StartupWMClass=$APP"
                echo "Terminal=false"
                echo "Categories=Education;"
            } > "$data_dir/applications/$APP.desktop"
            if command -v update-desktop-database >/dev/null 2>&1; then
                update-desktop-database "$data_dir/applications" >/dev/null 2>&1 || true
            fi
            ;;
    esac

    say ""
    say "$NOMBRE quedó instalado en $bin_dir/$APP"
    say "Ábrelo desde el menú de aplicaciones o escribe: $APP"

    case ":${PATH:-}:" in
        *":$bin_dir:"*) ;;
        *) say ""; say "Para abrirlo escribiendo «$APP», agrega $bin_dir a tu PATH." ;;
    esac

    if command -v ldd >/dev/null 2>&1; then
        _missing=$(ldd "$bin_dir/$APP" 2>/dev/null | awk '/not found/ {print $1}' | tr '\n' ' ')
        if [ -n "$_missing" ]; then
            say ""
            say "Aviso: faltan estas librerías del sistema: $_missing"
            say "Instálalas con:"
            webkit_hint
        fi
    fi
}

main "$@"
