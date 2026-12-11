# aiSuited — descargas

aiSuited es un tracker gratuito para estudiar tus propias manos de poker después de jugar.
Este repositorio reparte los programas ya compilados y sus instaladores. El código fuente
está disponible en el repositorio del tracker: `git clone https://git.aisuited.net/aisuited`.

Hay dos versiones, y cada una se instala por separado (pueden convivir):

- **aiSuited**: la interfaz completa, con transparencias y animaciones.
- **aiSuited Lite**: la interfaz Ultra Light, en blanco y negro, sin transparencias ni
  animaciones, para computadoras con pocos recursos.

Las dos leen las mismas manos y calculan las mismas stats. Cada una guarda su propia biblioteca.

## Instalar con el instalador

Descarga el instalador de la [última versión](https://github.com/fastestShipper/aisuited-descargas/releases/latest), ábrelo y sigue los pasos.

| | aiSuited | aiSuited Lite |
|---|---|---|
| Windows 10 y 11 (64 bits) | `aiSuited-windows-x64-setup.exe` | `aiSuited-Lite-windows-x64-setup.exe` |
| Ubuntu, Debian, Mint | `aiSuited-linux-amd64.deb` | `aiSuited-Lite-linux-amd64.deb` |
| Fedora, openSUSE | `aiSuited-linux-x86_64.rpm` | `aiSuited-Lite-linux-x86_64.rpm` |
| Cualquier Linux | `aiSuited-linux-x86_64.AppImage` | `aiSuited-Lite-linux-x86_64.AppImage` |

En Windows no hace falta ser administrador: se instala solo para tu usuario.

## Instalar desde la terminal

**Windows (PowerShell)**

```powershell
irm https://aisuited.net/install.ps1 | iex     # aiSuited
irm https://aisuited.net/lite.ps1 | iex        # aiSuited Lite
```

**Linux (x86-64)**

```sh
curl -fsSL https://aisuited.net/install.sh | sh     # aiSuited
curl -fsSL https://aisuited.net/lite.sh | sh        # aiSuited Lite
```

**Mac:** todavía no hay versión.

Los comandos:

- no piden contraseña ni permisos de administrador: instalan solo para tu usuario;
- descargan únicamente de este repositorio y comprueban la suma SHA-256 antes de instalar;
- si la suma no coincide, no instalan nada;
- no tocan tu biblioteca de manos.

En Linux, aiSuited queda en `~/.local/bin/aisuited` (Lite: `~/.local/bin/aisuited-lite`) y en el
menú de aplicaciones. Necesita GTK 3 y WebKitGTK 4.1; si faltan, el instalador lo avisa y muestra
el comando para tu distribución.

## Otras opciones

Fijar una versión:

```sh
curl -fsSL https://aisuited.net/install.sh | AISUITED_VERSION=0.3.0 sh
```
```powershell
$env:AISUITED_VERSION = '0.3.0'; irm https://aisuited.net/install.ps1 | iex
```

Quitar aiSuited en Linux (tus manos y tu biblioteca no se borran):

```sh
curl -fsSL https://aisuited.net/install.sh | sh -s -- --desinstalar
curl -fsSL https://aisuited.net/lite.sh | sh -s -- --desinstalar
```

En Windows se quita desde Configuración › Aplicaciones.

Los mismos scripts están en cada versión publicada, por si prefieres bajarlos de GitHub:
`https://github.com/fastestShipper/aisuited-descargas/releases/latest/download/install.sh`.

## Comprobar a mano

El instalador servido por aisuited.net lleva la huella de los paquetes de su versión. Ante una discrepancia, se detiene antes de instalar. Al usar un espejo de pruebas, `AISUITED_MANIFEST_SHA256` admite una huella obtenida de una fuente de confianza.

Cada versión trae `SHA256SUMS`. Para revisar un archivo descargado:

```sh
sha256sum -c --ignore-missing SHA256SUMS
```
```powershell
(Get-FileHash .\aiSuited-windows-x64-setup.exe -Algorithm SHA256).Hash
```

Los scripts son cortos y se pueden leer antes de ejecutarlos: [`install.sh`](install.sh),
[`install.ps1`](install.ps1), [`lite.sh`](lite.sh) y [`lite.ps1`](lite.ps1). Los de Lite salen
de los otros con [`generar-lite.sh`](generar-lite.sh) y solo cambian una línea.
