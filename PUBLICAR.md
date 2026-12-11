# Cómo publicar una versión (para quien mantiene el repo)

Una versión son estos archivos, **con estos nombres exactos**: los instaladores y la web los buscan por nombre en `releases/latest/download/`.

| Archivo | aiSuited Lite | Qué es |
|---|---|---|
| `aiSuited-windows-x64-setup.exe` | `aiSuited-Lite-windows-x64-setup.exe` | instalador NSIS de Tauri, por usuario (sin administrador) |
| `aiSuited-linux-x86_64` | `aiSuited-Lite-linux-x86_64` | binario suelto que instalan `install.sh` y `lite.sh` |
| `aiSuited-linux-amd64.deb` | `aiSuited-Lite-linux-amd64.deb` | paquete para Ubuntu, Debian y Mint |
| `aiSuited-linux-x86_64.rpm` | `aiSuited-Lite-linux-x86_64.rpm` | paquete para Fedora y openSUSE |
| `aiSuited-linux-x86_64.AppImage` | `aiSuited-Lite-linux-x86_64.AppImage` | para cualquier Linux, sin instalar |
| `aiSuited-icon.png` | `aiSuited-Lite-icon.png` | ícono del menú de Linux (512 × 512) |
| `install.sh`, `install.ps1` | `lite.sh`, `lite.ps1` | los scripts de este repo con la versión y la huella de los paquetes fijadas por el CI |
| `PAQUETES.sha256` | | sumas de los binarios e iconos que comprueban los instaladores |
| `SHA256SUMS` | | sumas de todo lo anterior |

No se arman a mano. Los compila, los junta y los prueba el flujo **Compilar y probar la versión** (`.github/workflows/version.yml`) del repositorio del tracker. Las versiones distribuibles se compilan en el repositorio público `fastestShipper/aisuited` al subir una etiqueta `vX.Y.Z`. Antes de etiquetar, registra el commit público revisado de los instaladores en `.github/descargas-revision` del tracker. El CI firma la procedencia de `SHA256SUMS` tras pasar las pruebas. Los scripts empaquetados llevan la huella de `PAQUETES.sha256`. Para pruebas locales con un espejo se admite la huella del manifiesto de la fixture mediante `AISUITED_MANIFEST_SHA256`.

El flujo también corre con cada push a una rama `lanzamiento/**`, y también se puede lanzar a mano. Toma los scripts de la rama de este repo que tenga el mismo nombre (si no existe, de `main`) y prueba:

- las sumas;
- `pruebas/probar.sh`, `probar-ps.sh` y `probar-debian.sh` (Debian 12, Ubuntu 24.04 y Fedora 41), con los binarios reales;
- en Linux: `curl | sh` y `lite.sh`, luego el recorrido completo de la app instalada (`qa/e2e.py`, también `--lite`), los dos `.deb` instalados juntos, los `.rpm` y los AppImage;
- en Windows: `irm | iex` de `install.ps1` y `lite.ps1` con un usuario **sin permisos de administrador**, el acceso del menú Inicio, la entrada de desinstalación del usuario y el recorrido completo de la app instalada.

## Publicar

1. Une a `main` la rama de este repo con los scripts de la versión (por ejemplo `lanzamiento/0.3.0`), para que el README y los scripts coincidan con lo publicado.
2. Con la ejecución verde del flujo (su número sale en la URL de Actions):

   ```sh
   ./publicar.sh 48448409791 --solo-bajar   # baja y comprueba; no toca GitHub
   ./publicar.sh 48448409791                # publica vX.Y.Z (pasa a ser releases/latest)
   ```

   `--borrador` la deja como borrador, sin que nadie la vea.

3. Activa los scripts en el servidor de aisuited.net con `activar-scripts.sh X.Y.Z`, que está con los demás scripts de despliegue del servidor. Baja los cuatro scripts de la versión publicada, comprueba sus sumas y los sirve como texto.

`releases/latest` ignora los borradores y las versiones marcadas como «pre-release».

## Vuelta atrás

- Versión: `gh release edit vVERSION_ANTERIOR -R fastestShipper/aisuited-descargas --latest`. Reactiva también los scripts web de la versión anterior para que vuelvan a instalar sus paquetes verificados. No se borra nada.
- Scripts en aisuited.net: `VOLVER.sh scripts`, junto a `activar-scripts.sh` en el servidor.

## Pruebas de los instaladores en tu equipo

Sin red y sin tocar tu equipo (usan un release de mentira en `127.0.0.1`):

```sh
pruebas/probar.sh [binario] [binario-lite]           # install.sh y lite.sh, su convivencia y que lite.* esté al día
pruebas/probar-debian.sh [binario] [binario-lite]    # dash de Debian en podman; IMAGEN=… para otra distribución
pruebas/probar-ps.sh /ruta/a/pwsh                    # install.ps1 y lite.ps1 con PowerShell 7; el .exe se sustituye por un doble
```

`lite.sh` y `lite.ps1` salen de `install.sh` e `install.ps1` con `sh generar-lite.sh`: solo cambia la línea de la edición. Si cambias un instalador, vuelve a generarlos.
