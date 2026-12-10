#!/usr/bin/env bash
# Publica una versión de aiSuited en este repositorio a partir de una ejecución verde del flujo
# «Compilar y probar la versión» del repositorio del tracker (fastestShipper/aiSuited).
#
#   ./publicar.sh RUN_ID              baja la versión de esa ejecución, comprueba las sumas y la publica
#   ./publicar.sh RUN_ID --borrador   igual, pero la deja como borrador (no la ve nadie; releases/latest no cambia)
#   ./publicar.sh RUN_ID --solo-bajar deja la carpeta lista y no toca GitHub
#
# Vuelta atrás (sin borrar nada):  gh release edit vX.Y.Z -R fastestShipper/aisuited-descargas --draft=true
#   La versión vuelve a borrador; releases/latest apunta otra vez a la anterior.
set -euo pipefail
RUN=${1:?indica el número de la ejecución verde de «Compilar y probar la versión»}
MODO=${2:-}
TRACKER=fastestShipper/aisuited-dev
AQUI=fastestShipper/aisuited-descargas
[[ $RUN =~ ^[0-9]+$ ]] || { echo "Número de ejecución no válido" >&2; exit 1; }

estado=$(gh run view "$RUN" -R "$TRACKER" --json status,conclusion,workflowName,headBranch,headSha \
    --jq '[.status,.conclusion,.workflowName,.headBranch,.headSha]|join(" ")')
read -r st concl flujo_y_rama <<<"$estado"
echo "Ejecución $RUN: $estado"
[ "$st" = completed ] && [ "$concl" = success ] || { echo "La ejecución no terminó en verde: no se publica." >&2; exit 1; }
case $estado in *"Compilar y probar la versión"*) ;; *) echo "No es el flujo «Compilar y probar la versión»." >&2; exit 1 ;; esac

nombre=$(gh api "repos/$TRACKER/actions/runs/$RUN/artifacts" --jq '.artifacts[].name' | grep -E '^version-[0-9]+\.[0-9]+\.[0-9]+$')
version=${nombre#version-}
dir=$(pwd)/aiSuited-$version
[ ! -e "$dir" ] || { echo "Ya existe $dir: muévelo antes de volver a bajar." >&2; exit 1; }
gh run download "$RUN" -R "$TRACKER" -n "$nombre" -D "$dir"
(cd "$dir" && sha256sum -c --quiet SHA256SUMS) || { echo "Las sumas no coinciden: no se publica." >&2; exit 1; }
for f in install.sh install.ps1 lite.sh lite.ps1; do
    cmp -s "$dir/$f" "$f" || echo "Aviso: $f de la versión es distinto del de esta rama de aisuited-descargas."
done
echo "Versión $version lista en $dir"
cat "$dir/ORIGEN.txt"

notas=$dir/../NOTAS-$version.md
cat > "$notas" <<NOTAS
aiSuited $version: tracker gratuito para estudiar tus propias manos de póker después de jugar. Funciona sin conexión y no necesita cuenta.

Viene en dos versiones, y cada una se instala por separado:
- **aiSuited**: la interfaz completa, con transparencias y animaciones.
- **aiSuited Lite**: la interfaz Ultra Light, en blanco y negro, sin transparencias ni animaciones, para computadoras con pocos recursos.

Las dos leen las mismas manos y calculan las mismas stats.

### Instalar
Descarga el instalador de tu sistema (abajo), ábrelo y sigue los pasos. O desde la terminal:

| | aiSuited | aiSuited Lite |
|---|---|---|
| Windows (PowerShell) | \`irm https://aisuited.app/install.ps1 \| iex\` | \`irm https://aisuited.app/lite.ps1 \| iex\` |
| Linux | \`curl -fsSL https://aisuited.app/install.sh \| sh\` | \`curl -fsSL https://aisuited.app/lite.sh \| sh\` |

- **Windows 10 y 11 (64 bits):** \`aiSuited-windows-x64-setup.exe\` · \`aiSuited-Lite-windows-x64-setup.exe\`. Se instala solo para tu usuario, sin permisos de administrador. El instalador no está firmado: si Windows muestra «Windows protegió su PC», toca «Más información» y luego «Ejecutar de todas formas».
- **Ubuntu, Debian, Mint:** \`aiSuited-linux-amd64.deb\` · \`aiSuited-Lite-linux-amd64.deb\`
- **Fedora, openSUSE:** \`aiSuited-linux-x86_64.rpm\` · \`aiSuited-Lite-linux-x86_64.rpm\`
- **Cualquier Linux:** \`aiSuited-linux-x86_64.AppImage\` · \`aiSuited-Lite-linux-x86_64.AppImage\`
- **Mac:** todavía no hay versión.

Comprueba cualquier descarga con \`SHA256SUMS\` (\`sha256sum -c --ignore-missing SHA256SUMS\`). El código fuente está disponible: \`git clone https://git.aisuited.app/aisuited\`.
NOTAS

[ "$MODO" != --solo-bajar ] || { echo "Notas: $notas"; exit 0; }
archivos=()
while read -r _ f; do archivos+=("$dir/${f#\*}"); done < "$dir/SHA256SUMS"
archivos+=("$dir/SHA256SUMS")
extra=(); [ "$MODO" != --borrador ] || extra=(--draft)
gh release create "v$version" -R "$AQUI" --title "aiSuited $version" --notes-file "$notas" --target main "${extra[@]}" "${archivos[@]}"
echo "Publicada: https://github.com/$AQUI/releases/tag/v$version"
echo "Vuelta atrás: gh release edit v$version -R $AQUI --draft=true"
