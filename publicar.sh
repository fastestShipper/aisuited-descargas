#!/usr/bin/env bash
# Publica una versión de aiSuited en este repositorio a partir de una ejecución verde del flujo
# «Compilar y probar la versión» del repositorio del tracker (fastestShipper/aiSuited).
#
#   ./publicar.sh RUN_ID              baja la versión de esa ejecución, comprueba las sumas y la publica
#   ./publicar.sh RUN_ID --borrador   igual, pero la deja como borrador (no la ve nadie; releases/latest no cambia)
#   ./publicar.sh RUN_ID --solo-bajar deja la carpeta lista y no toca GitHub
#
# Si hace falta retirar la recomendación, marca como latest una versión anterior verificada.
set -euo pipefail
RUN=${1:?indica el número de la ejecución verde de «Compilar y probar la versión»}
MODO=${2:-}
TRACKER=fastestShipper/aisuited
AQUI=fastestShipper/aisuited-descargas
[[ $RUN =~ ^[0-9]+$ ]] || { echo "Número de ejecución no válido" >&2; exit 1; }

case "$MODO" in ""|--borrador|--solo-bajar) ;; *) echo "Opción desconocida: $MODO" >&2; exit 2 ;; esac
run=$(gh api "repos/$TRACKER/actions/runs/$RUN")
jq -e '.conclusion == "success" and .status == "completed" and .event == "push"
       and .path == ".github/workflows/version.yml"' <<<"$run" >/dev/null || {
    echo "Se requiere una compilación pública terminada y aprobada." >&2; exit 1;
}
commit=$(jq -r .head_sha <<<"$run")
nombre=$(gh api "repos/$TRACKER/actions/runs/$RUN/artifacts" --jq '.artifacts[].name' | grep -E '^version-[0-9]+\.[0-9]+\.[0-9]+$')
[[ $nombre =~ ^version-([0-9]+\.[0-9]+\.[0-9]+)$ ]] || { echo "Artefacto de versión ambiguo." >&2; exit 1; }
version=${BASH_REMATCH[1]}
tag="v$version"
tag_commit=$(gh api "repos/$TRACKER/commits/$tag" --jq .sha)
comparacion=$(gh api "repos/$TRACKER/compare/$commit...main" --jq .status)
[[ $comparacion == ahead || $comparacion == identical ]] || { echo "El commit de la etiqueta debe estar en main." >&2; exit 1; }
[[ $tag_commit == "$commit" ]] || { echo "El commit del CI difiere de la etiqueta pública." >&2; exit 1; }
dir=$(pwd)/aiSuited-$version
[ ! -e "$dir" ] || { echo "Ya existe $dir: muévelo antes de volver a bajar." >&2; exit 1; }
gh run download "$RUN" -R "$TRACKER" -n "$nombre" -D "$dir"
gh attestation verify "$dir/SHA256SUMS" -R "$TRACKER" \
    --signer-workflow "$TRACKER/.github/workflows/version.yml" --source-ref "refs/tags/$tag" \
    --source-digest "$commit" --deny-self-hosted-runners
(cd "$dir" && sha256sum -c --quiet SHA256SUMS) || { echo "Las sumas no coinciden: no se publica." >&2; exit 1; }
echo "Versión $version lista en $dir"
cat "$dir/ORIGEN.txt"

notas=$dir/../NOTAS-$version.md
cat > "$notas" <<NOTAS
aiSuited $version: tracker gratuito para estudiar tus propias manos de poker después de jugar. Funciona sin conexión y no necesita cuenta.

Viene en dos versiones, y cada una se instala por separado:
- **aiSuited**: la interfaz completa, con transparencias y animaciones.
- **aiSuited Lite**: la interfaz Ultra Light, en blanco y negro, sin transparencias ni animaciones, para computadoras con pocos recursos.

Las dos leen las mismas manos y calculan las mismas stats.

### Instalar
Descarga el instalador de tu sistema (abajo), ábrelo y sigue los pasos. O desde la terminal:

| | aiSuited | aiSuited Lite |
|---|---|---|
| Windows (PowerShell) | \`irm https://aisuited.net/install.ps1 \| iex\` | \`irm https://aisuited.net/lite.ps1 \| iex\` |
| Linux | \`curl -fsSL https://aisuited.net/install.sh \| sh\` | \`curl -fsSL https://aisuited.net/lite.sh \| sh\` |

- **Windows 10 y 11 (64 bits):** \`aiSuited-windows-x64-setup.exe\` · \`aiSuited-Lite-windows-x64-setup.exe\`. Se instala solo para tu usuario, sin permisos de administrador. Comprueba la procedencia del instalador antes de abrirlo.
- **Ubuntu, Debian, Mint:** \`aiSuited-linux-amd64.deb\` · \`aiSuited-Lite-linux-amd64.deb\`
- **Fedora, openSUSE:** \`aiSuited-linux-x86_64.rpm\` · \`aiSuited-Lite-linux-x86_64.rpm\`
- **Cualquier Linux:** \`aiSuited-linux-x86_64.AppImage\` · \`aiSuited-Lite-linux-x86_64.AppImage\`
- **Mac:** todavía no hay versión.

Comprueba cualquier descarga con \`SHA256SUMS\` (\`sha256sum -c --ignore-missing SHA256SUMS\`).
NOTAS

[ "$MODO" != --solo-bajar ] || { echo "Notas: $notas"; exit 0; }
archivos=()
while read -r _ f; do archivos+=("$dir/${f#\*}"); done < "$dir/SHA256SUMS"
archivos+=("$dir/SHA256SUMS")
gh release create "$tag" -R "$AQUI" --draft --title "aiSuited $version" --notes-file "$notas" --target main "${archivos[@]}"
if [[ $MODO != --borrador ]]; then gh release edit "$tag" -R "$AQUI" --draft=false; fi
echo "https://github.com/$AQUI/releases/tag/$tag"
