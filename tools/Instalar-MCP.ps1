# Recuperar el binario fijado. El complemento y su licencia se conservan en Git.
param([switch]$Registrar)
. "$PSScriptRoot\Comun.ps1"
$dir = Join-Path $Local 'mcp-0.19.0'
$nombre = 'godot-mcp-x86_64-pc-windows-msvc.zip'
$archivo = Join-Path $dir $nombre
$binario = Join-Path "$archivo.files" 'godot-mcp.exe'
$hash = 'bf3c68a5cb624927d88e5761f58d025644bf37739a99d8017258164d98572774'
[void][IO.Directory]::CreateDirectory($dir)
if (!(Test-Path -LiteralPath $archivo)) {
    Invoke-WebRequest -UseBasicParsing -Uri "https://github.com/zeegzoog/godot-mcp/releases/download/v0.19.0/$nombre" -OutFile $archivo -TimeoutSec 120
}
if ((Get-FileHash -LiteralPath $archivo).Hash -ne $hash) { throw 'ZIP inesperado. Revisar origen y version.' }
if (!(Test-Path -LiteralPath $binario)) {
    Expand-Archive -LiteralPath $archivo -DestinationPath "$archivo.files"
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead($archivo)
try {
    $entrada = $zip.GetEntry('godot-mcp.exe').Open()
    try { $esperado = (Get-FileHash -InputStream $entrada).Hash } finally { $entrada.Dispose() }
} finally { $zip.Dispose() }
if ((Get-FileHash -LiteralPath $binario).Hash -ne $esperado) { throw 'El ejecutable no coincide con el ZIP' }
& $binario --version
if ($LASTEXITCODE) { throw 'Servidor no ejecutable' }
if ($Registrar) {
    $godot = Buscar-Godot
    $servers = (codex.cmd mcp list --json | ConvertFrom-Json)
    if ($LASTEXITCODE) { throw 'No se pudo consultar Codex' }
    if ($servers.name -contains 'godot') { throw 'Ya existe godot. No se sobrescribe el registro.' }
    $base = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }
    $cfg = Join-Path $base 'config.toml'
    if (Test-Path -LiteralPath $cfg) {
        $bak = "$cfg.unscripted-$(Get-Date -Format yyyyMMdd-HHmmss).bak"
        [IO.File]::Copy($cfg,$bak,$false)
        if ((Get-FileHash $cfg).Hash -ne (Get-FileHash $bak).Hash) { throw 'Respaldo incorrecto' }
        Write-Host "Respaldo $bak"
    }
    codex.cmd mcp add godot --env "GODOT_PATH=$godot" -- $binario --feedback off
    if ($LASTEXITCODE) { throw 'No se pudo registrar godot' }
    $despues = (codex.cmd mcp list --json | ConvertFrom-Json)
    if (!($despues | Where-Object { $_.name -eq 'godot' -and $_.enabled })) { throw 'Comprobar registro' }
    foreach ($item in $servers) {
        $actual = $despues | Where-Object name -eq $item.name
        if (($item | ConvertTo-Json -Depth 12) -cne ($actual | ConvertTo-Json -Depth 12)) { throw "Revisar $($item.name)" }
    }
}
