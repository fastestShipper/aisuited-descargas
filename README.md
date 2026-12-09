# aiSuited — descargas

aiSuited es un tracker gratuito para estudiar tus propias manos de póker después de jugar.
Este repositorio solo reparte los programas ya compilados y sus instaladores.

## Instalar desde la terminal

**Linux (x86-64)**

```sh
curl -fsSL https://github.com/fastestShipper/aisuited-descargas/releases/latest/download/install.sh | sh
```

**Windows (PowerShell, 64 bits)**

```powershell
irm https://github.com/fastestShipper/aisuited-descargas/releases/latest/download/install.ps1 | iex
```

**Mac:** todavía no hay versión.

Los dos instaladores:

- no piden contraseña ni permisos de administrador: instalan solo para tu usuario;
- descargan únicamente de este repositorio y comprueban la suma SHA256 antes de instalar;
- si la suma no coincide, no instalan nada;
- no tocan tu biblioteca de manos.

En Linux, aiSuited queda en `~/.local/bin/aisuited` y en el menú de aplicaciones. Necesita GTK 3 y
WebKitGTK 4.1; si faltan, el instalador lo avisa y muestra el comando para tu distribución.

## Otras opciones

Fijar una versión:

```sh
curl -fsSL https://github.com/fastestShipper/aisuited-descargas/releases/download/v0.2.4/install.sh | AISUITED_VERSION=0.2.4 sh
```
```powershell
$env:AISUITED_VERSION = '0.2.4'; irm https://github.com/fastestShipper/aisuited-descargas/releases/download/v0.2.4/install.ps1 | iex
```

Quitar aiSuited en Linux (tus manos y tu biblioteca no se borran):

```sh
curl -fsSL https://github.com/fastestShipper/aisuited-descargas/releases/latest/download/install.sh | sh -s -- --desinstalar
```

En Windows se quita desde Configuración › Aplicaciones.

## Comprobar a mano

Cada versión trae `SHA256SUMS`. Para revisar un archivo descargado:

```sh
sha256sum -c --ignore-missing SHA256SUMS
```
```powershell
(Get-FileHash .\aiSuited-windows-x64-setup.exe -Algorithm SHA256).Hash
```

Los scripts son cortos y se pueden leer antes de ejecutarlos: [`install.sh`](install.sh) e [`install.ps1`](install.ps1).
