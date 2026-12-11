# Instalador de aiSuited para Windows (64 bits).
#
#   aiSuited        irm https://aisuited.net/install.ps1 | iex
#   aiSuited Lite   irm https://aisuited.net/lite.ps1 | iex
#
# aiSuited Lite es la interfaz Ultra Light (sin transparencias ni animaciones) para
# computadoras con pocos recursos. Lee las mismas manos y calcula las mismas stats.
# Las dos se pueden tener instaladas a la vez.
#
# No pide permisos de administrador: el instalador de aiSuited es por usuario.
#
# Variables opcionales (definelas antes, por ejemplo: $env:AISUITED_VERSION = '0.3.0'):
#   AISUITED_VERSION   fija una version (por defecto, la ultima)
#   AISUITED_BASE_URL  carpeta con los archivos de la version (para pruebas o un espejo)
#
# Los archivos se descargan de https://github.com/fastestShipper/aisuited-descargas/releases
# y se comprueban con su suma SHA-256 antes de instalar nada.
#
# Todo vive dentro de una funcion para que un guion cortado a medias no ejecute nada.

function Install-AiSuited {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    } catch { }

    # La unica diferencia entre install.ps1 y lite.ps1 es esta linea (lite.ps1 sale de generar-lite.sh).
    $edicion = 'aisuited'

    $AISUITED_BUILD_VERSION = '0.3.2'
    $AISUITED_BUILD_DIGEST = ''
    $repo = 'fastestShipper/aisuited-descargas'
    if ($edicion -eq 'lite') {
        $nombre = 'aiSuited Lite'; $asset = 'aiSuited-Lite-windows-x64-setup.exe'; $exeName = 'aisuited-lite.exe'
    } else {
        $nombre = 'aiSuited'; $asset = 'aiSuited-windows-x64-setup.exe'; $exeName = 'aisuited.exe'
    }

    if ($env:OS -ne 'Windows_NT') {
        throw 'Este instalador es para Windows. En Linux usa el comando de curl.'
    }
    if (-not [Environment]::Is64BitOperatingSystem) {
        throw "$nombre necesita un Windows de 64 bits."
    }

    $v = if ($env:AISUITED_VERSION) { $env:AISUITED_VERSION -replace '^v', '' } else { $AISUITED_BUILD_VERSION }
    if ($v -notmatch '^[0-9A-Za-z._-]+$') { throw 'AISUITED_VERSION no es valida.' }
    $base = if ($env:AISUITED_BASE_URL) { $env:AISUITED_BASE_URL.TrimEnd('/') } else { "https://github.com/$repo/releases/download/v$v" }
    $manifest = 'SHA256SUMS'
    if ($env:AISUITED_BASE_URL -and $env:AISUITED_MANIFEST_SHA256) {
        $pin = $env:AISUITED_MANIFEST_SHA256
    } elseif ($v -eq $AISUITED_BUILD_VERSION -and $AISUITED_BUILD_DIGEST) {
        $manifest = 'PAQUETES.sha256'
        $pin = $AISUITED_BUILD_DIGEST
    } else {
        $historic = @{
            '0.3.0' = '2522e4b9e442178daaa943e9ec75ab056b70436a0976e57e94fc3d1b8467a2e6'
            '0.3.1' = 'b1f1bd0558bed532d5c3d39cd5c4c57fc1dc73c89c67ba6de6561dfd916346f2'
            '0.3.2' = '66154501e5765191c144936b180715916301dddd11edef8c34b547415fa71271'
        }
        $pin = $historic[$v]
    }

    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('aisuited-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $sumsPath = Join-Path $tmp 'SHA256SUMS'
        $exePath  = Join-Path $tmp $asset

        Write-Host "Descargando $nombre..."
        Invoke-WebRequest -Uri "$base/$manifest" -OutFile $sumsPath -UseBasicParsing
        if ($pin) {
            if ((Get-FileHash -LiteralPath $sumsPath -Algorithm SHA256).Hash -ne $pin) { throw 'La huella del manifiesto no coincide.' }
        } else {
            $gh = Get-Command gh -CommandType Application -ErrorAction Stop
            & $gh.Source attestation verify $sumsPath -R fastestShipper/aisuited --signer-workflow fastestShipper/aisuited/.github/workflows/version.yml --source-ref "refs/tags/v$v" --deny-self-hosted-runners
            if ($LASTEXITCODE -ne 0) { throw 'Procedencia sin confirmar.' }
        }
        Invoke-WebRequest -Uri "$base/$asset" -OutFile $exePath -UseBasicParsing

        $want = $null
        foreach ($line in ((Get-Content -LiteralPath $sumsPath -Raw) -split "`r?`n")) {
            if ($line -match '^\s*([0-9A-Fa-f]{64})\s+\*?(.+?)\s*$' -and $Matches[2] -eq $asset) {
                $want = $Matches[1].ToLowerInvariant()
                break
            }
        }
        if (-not $want) { throw "SHA256SUMS no incluye $asset." }
        # SHA-256 con .NET: funciona igual en Windows PowerShell 5.1 y en PowerShell 7.
        $sha = [Security.Cryptography.SHA256]::Create()
        $stream = [IO.File]::OpenRead($exePath)
        try { $got = -join ($sha.ComputeHash($stream) | ForEach-Object { $_.ToString('x2') }) }
        finally { $stream.Dispose(); $sha.Dispose() }
        if ($got -ne $want) {
            throw "La suma de $asset no coincide (esperada $want, obtenida $got). No se instalo nada."
        }
        Write-Host 'Descarga comprobada (SHA256).'

        Write-Host 'Instalando...'
        $p = Start-Process -FilePath $exePath -ArgumentList '/S' -Wait -PassThru
        if ($p.ExitCode -ne 0) { throw "El instalador termino con el codigo $($p.ExitCode)." }

        Write-Host ''
        Write-Host "$nombre quedo instalado. Abrelo desde el menu Inicio."
        if ($env:LOCALAPPDATA) {
            $exe = Join-Path (Join-Path $env:LOCALAPPDATA $nombre) $exeName
            if (Test-Path -LiteralPath $exe) { Write-Host "Programa: $exe" }
        }
        Write-Host "Para quitarlo: Configuracion > Aplicaciones > $nombre (tus manos y tu biblioteca no se borran)."
    }
    finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Install-AiSuited
