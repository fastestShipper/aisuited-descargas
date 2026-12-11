#!/usr/bin/env bash
# Prueba install.ps1 con PowerShell 7 en Linux, con un release de mentira en 127.0.0.1.
# El instalador de Windows (.exe) se reemplaza por un doble de Start-Process: lo que se
# prueba es la descarga, la suma SHA256, los argumentos (/S), los códigos de salida y la limpieza.
# Prueba install.ps1 (aiSuited) y lite.ps1 (aiSuited Lite).
# Uso:  pruebas/probar-ps.sh /ruta/a/pwsh
set -u
pwsh=${1:?indica la ruta de pwsh}
aqui=$(cd "$(dirname "$0")/.." && pwd)
if [ -z "${EDICION_PRUEBA:-}" ]; then
    EDICION_PRUEBA=aisuited "$0" "$pwsh"; r1=$?
    EDICION_PRUEBA=lite "$0" "$pwsh"; r2=$?
    [ $r1 -eq 0 ] && [ $r2 -eq 0 ]; exit
fi
if [ "$EDICION_PRUEBA" = lite ]; then GUION=lite.ps1; ASSET=aiSuited-Lite-windows-x64-setup.exe; NOMBRE="aiSuited Lite"
else GUION=install.ps1; ASSET=aiSuited-windows-x64-setup.exe; NOMBRE="aiSuited"; fi
echo "== $NOMBRE ($GUION)"
work=$(mktemp -d); srv=""
trap '[ -z "$srv" ] || kill "$srv" 2>/dev/null; rm -rf "$work"' EXIT
rel="$work/release"; mkdir -p "$rel" "$work/tmp"
printf 'MZ instalador de mentira' > "$rel/$ASSET"
cp "$aqui/$GUION" "$rel/$GUION"
( cd "$rel" && sha256sum "$ASSET" > SHA256SUMS )
port=$(python3 -I -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')
python3 -I -m http.server "$port" --bind 127.0.0.1 --directory "$rel" >/dev/null 2>&1 & srv=$!
for _ in $(seq 50); do curl -fs "http://127.0.0.1:$port/SHA256SUMS" >/dev/null 2>&1 && break; sleep 0.1; done

cat > "$work/t.ps1" <<'PS'
param($Url, $Rel, $Work, $Guion, $Asset, $Nombre)
$ErrorActionPreference = 'Continue'
$ok = 0; $mal = 0
function Check($desc, [bool]$cond) { if ($cond) { Write-Host "  ok   $desc"; $script:ok++ } else { Write-Host "  MAL  $desc"; $script:mal++ } }

function Start-Process {
    param([string]$FilePath, [string[]]$ArgumentList, [switch]$Wait, [switch]$PassThru)
    $global:SP_ran = $true
    $global:SP_args = $ArgumentList
    $global:SP_existia = Test-Path -LiteralPath $FilePath
    $code = 0; if ($env:FAKE_INSTALLER_EXIT) { $code = [int]$env:FAKE_INSTALLER_EXIT }
    [pscustomobject]@{ ExitCode = $code }
}
function Correr {  # ejecuta como lo haría el usuario: irm | iex
    $global:SP_ran = $false; $global:SP_args = $null; $global:err = $null; $global:out = $null
    $env:TMPDIR = "$Work/tmp"
    try { $global:out = (Invoke-RestMethod "$Url/$Guion" | Invoke-Expression 6>&1 | Out-String) }
    catch { $global:err = $_.Exception.Message }
}
$env:OS = 'Windows_NT'; $env:AISUITED_BASE_URL = $Url
$pinOriginal = (Get-FileHash "$Rel/SHA256SUMS").Hash
$env:AISUITED_MANIFEST_SHA256 = $pinOriginal
$sumsOriginal = Get-Content -LiteralPath "$Rel/SHA256SUMS" -Raw

Write-Host '1. Instalacion normal (irm | iex)'
Correr
Check 'no hay error' ($null -eq $err)
Check 'llamo al instalador con /S' ($SP_ran -and ($SP_args -contains '/S'))
Check 'el instalador existia y estaba verificado al ejecutarse' $SP_existia
Check 'avisa que quedo instalado con su nombre' ($out -match ([regex]::Escape($Nombre) + ' quedo instalado'))
Check 'no deja carpetas temporales' (-not (Get-ChildItem "$Work/tmp" -Filter 'aisuited-*' -ErrorAction SilentlyContinue))

Write-Host '2. Suma alterada: no ejecuta nada'
$bad = $sumsOriginal -replace '^[0-9a-f]', '0'
[IO.File]::WriteAllText("$Rel/SHA256SUMS", $bad)
Correr
Check 'falla y dice que no coincide' ($err -match 'no coincide')
Check 'no ejecuto el instalador' (-not $SP_ran)
Check 'no deja carpetas temporales' (-not (Get-ChildItem "$Work/tmp" -Filter 'aisuited-*' -ErrorAction SilentlyContinue))

Move-Item "$Rel/$Asset" "$Work/original.exe"
[IO.File]::WriteAllText("$Rel/$Asset", "Otro instalador de prueba")
$otro = (Get-FileHash "$Rel/$Asset").Hash.ToLowerInvariant()
[IO.File]::WriteAllText("$Rel/SHA256SUMS", "$otro  $Asset`n")
Correr
Check 'rechaza otro paquete con sumas coherentes' (($err -match 'no coincide') -and (-not $SP_ran))
Move-Item -Force "$Work/original.exe" "$Rel/$Asset"

Write-Host '3. SHA256SUMS con CRLF, marca * y mayusculas'
$h = ($sumsOriginal -split '\s+')[0].ToUpper()
[IO.File]::WriteAllText("$Rel/SHA256SUMS", "$h *$Asset`r`n")
$env:AISUITED_MANIFEST_SHA256 = (Get-FileHash "$Rel/SHA256SUMS").Hash
Correr
Check 'lo acepta' (($null -eq $err) -and $SP_ran)

Write-Host '4. SHA256SUMS sin el archivo'
[IO.File]::WriteAllText("$Rel/SHA256SUMS", ("0" * 64) + "  otro.exe`n")
$env:AISUITED_MANIFEST_SHA256 = (Get-FileHash "$Rel/SHA256SUMS").Hash
Correr
Check 'falla: no incluye el archivo' ($err -match 'no incluye')
Check 'no ejecuto el instalador' (-not $SP_ran)
[IO.File]::WriteAllText("$Rel/SHA256SUMS", $sumsOriginal)
$env:AISUITED_MANIFEST_SHA256 = $pinOriginal

Write-Host '5. El instalador falla (codigo 1603)'
$env:FAKE_INSTALLER_EXIT = '1603'; Correr; Remove-Item Env:FAKE_INSTALLER_EXIT
Check 'falla y muestra el codigo' ($err -match '1603')

Write-Host '6. Archivo que falta en el servidor'
Move-Item "$Rel/$Asset" "$Work/guardado.exe"
Correr
Check 'falla' ($null -ne $err)
Check 'no ejecuto el instalador' (-not $SP_ran)
Move-Item "$Work/guardado.exe" "$Rel/$Asset"

Write-Host '7. No es Windows'
$env:OS = ''; Correr; $env:OS = 'Windows_NT'
Check 'falla y lo dice' ($err -match 'para Windows')

Write-Host '8. Version no valida'
Remove-Item Env:AISUITED_BASE_URL; $env:AISUITED_VERSION = '1;calc'
Correr; Remove-Item Env:AISUITED_VERSION; $env:AISUITED_BASE_URL = $Url
Check 'la rechaza' ($err -match 'no es valida')

Write-Host '9. El script es ASCII puro (irm lo puede leer en cualquier codificacion)'
Check 'sin caracteres fuera de ASCII' (-not ([IO.File]::ReadAllBytes("$Rel/$Guion") | Where-Object { $_ -gt 127 }))

Write-Host ''; Write-Host "Resultado: $ok bien, $mal mal"
if ($mal -gt 0) { exit 1 }
PS
"$pwsh" -NoProfile -File "$work/t.ps1" -Url "http://127.0.0.1:$port" -Rel "$rel" -Work "$work" -Guion "$GUION" -Asset "$ASSET" -Nombre "$NOMBRE"
