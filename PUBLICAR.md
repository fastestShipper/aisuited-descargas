# Cómo publicar una versión (para quien mantiene el repo)

Una versión son estos archivos, **con estos nombres exactos** (los instaladores los buscan por nombre):

| Archivo | De dónde sale |
|---|---|
| `aiSuited-windows-x64-setup.exe` | instalador NSIS de Tauri: `target/release/bundle/nsis/*.exe` del flujo `validar-windows.yml` del repo privado `aiSuited`, renombrado |
| `aiSuited-linux-x86_64` | `cargo build --locked --release` (con `escritorio/compilar.sh` para que no queden rutas de la máquina), renombrado |
| `aiSuited-icon.png` | `escritorio/icons/icon.png` (512 × 512) |
| `SHA256SUMS` | `sha256sum aiSuited-windows-x64-setup.exe aiSuited-linux-x86_64 aiSuited-icon.png > SHA256SUMS` |
| `install.sh`, `install.ps1` | los de este repo, sin cambios (se suben a cada versión para que `releases/latest/download/install.sh` exista) |

```sh
gh release create v0.2.4 -R fastestShipper/aisuited-descargas --title "aiSuited 0.2.4" \
  aiSuited-windows-x64-setup.exe aiSuited-linux-x86_64 aiSuited-icon.png SHA256SUMS install.sh install.ps1
```

`releases/latest` ignora los borradores y las versiones marcadas como «pre-release».

Antes de anunciar el comando, repite la instalación en una máquina limpia (un contenedor para Linux y una
Windows de verdad para `install.ps1`).

## Pruebas de los instaladores

Sin red y sin tocar tu equipo (usan un release de mentira en `127.0.0.1`):

```sh
pruebas/probar.sh [binario-real]            # install.sh: instalar, actualizar, suma alterada, ARM/Mac, librerías, desinstalar
pruebas/probar-debian.sh [binario-real]     # install.sh con el dash de Debian (podman; baja la imagen y curl)
pruebas/probar-ps.sh /ruta/a/pwsh           # install.ps1 con PowerShell 7 en Linux; el .exe se sustituye por un doble
```

Lo que estas pruebas **no** cubren: Windows PowerShell 5.1 y la ejecución real del instalador NSIS en Windows.
