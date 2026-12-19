$ErrorActionPreference = 'Stop'
$Raiz = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$Local = Join-Path $Raiz '.local'
[void][IO.Directory]::CreateDirectory($Local)
if (!(Test-Path -LiteralPath (Join-Path $Raiz 'project.godot') -PathType Leaf)) { throw "Falta project.godot en $Raiz" }

function Buscar-Godot {
    $candidatos = @($env:GODOT_PATH, [Environment]::GetEnvironmentVariable('GODOT_PATH','User'),
        [Environment]::GetEnvironmentVariable('GODOT_PATH','Machine'))
    foreach ($n in 'godot','godot_console','godot4') {
        $cmd = Get-Command $n -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { $candidatos += $cmd.Source }
    }
    $candidatos += @("$HOME\GodotBin\godot.cmd","$HOME\GodotBin\godot_console.cmd")
    foreach ($ruta in "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_v4.8*win64.exe",
            "$HOME\GodotBin\Godot*win64.exe","$env:ProgramFiles\Godot*\Godot*.exe") {
        $candidatos += @(Get-ChildItem -Path $ruta -File -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName)
    }
    foreach ($ruta in $candidatos) {
        if (!$ruta -or !(Test-Path -LiteralPath $ruta -PathType Leaf)) { continue }
        if ($ruta -match '\.cmd$') {
            # Leer un lanzador simple sin ejecutar comandos arbitrarios del archivo.
            if ((Get-Content -LiteralPath $ruta -Raw) -notmatch '(?im)^\s*"([^"]+\.exe)"\s+%\*\s*$') { continue }
            $ruta = [Environment]::ExpandEnvironmentVariables($Matches[1])
        }
        if ($ruta -notmatch '\.exe$') { continue }
        $gui = $ruta -replace '_console\.exe$','.exe'
        if (Test-Path -LiteralPath $gui -PathType Leaf) { return (Resolve-Path -LiteralPath $gui).Path }
    }
    throw 'No se encontro Godot 4.8. Configura GODOT_PATH con la ruta del .exe.'
}

function Iniciar-ProcesoLocal {
    param([string]$Binario, [string[]]$Argumentos, [int]$Limite=75, [switch]$Interactivo, [switch]$SinPuente)
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.WorkingDirectory = $Raiz
    $info.FileName = $Binario
    $info.UseShellExecute = $false
    $info.Arguments = ($Argumentos | ForEach-Object {
        if ($_ -match '["\r\n]') { throw 'Argumento no permitido' }
        '"' + ($_ -replace '(\\+)$','$1$1') + '"'
    }) -join ' '
    if ($SinPuente) { $info.EnvironmentVariables['GODOT_MCP_NO_BRIDGE'] = '1' }
    if (!$Interactivo) {
        $info.CreateNoWindow = $true
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        $info.StandardOutputEncoding = [Text.Encoding]::UTF8
        $info.StandardErrorEncoding = [Text.Encoding]::UTF8
    }
    $proceso = [Diagnostics.Process]::Start($info)
    try {
        if ($Interactivo) {
            if ($proceso.WaitForExit(1700)) { throw "Cierre prematuro. Codigo $($proceso.ExitCode). Revisa el registro." }
            Write-Host "Godot iniciado. PID $($proceso.Id)"
            return
        }
        $salida = $proceso.StandardOutput.ReadToEndAsync()
        $errores = $proceso.StandardError.ReadToEndAsync()
        if (!$proceso.WaitForExit($Limite * 1000)) {
            if (!$proceso.HasExited) { $proceso.Kill(); [void]$proceso.WaitForExit(5000) }
            throw "Tiempo agotado tras $Limite s. PID $($proceso.Id)"
        }
        if (!$salida.Wait(3000) -or !$errores.Wait(3000)) { throw 'Tiempo agotado leyendo salida' }
        $texto = ($salida.Result + [Environment]::NewLine + $errores.Result).Trim()
        if ($proceso.ExitCode -ne 0) { throw "Codigo $($proceso.ExitCode) en $Binario. $texto" }
        return $texto
    } finally { $proceso.Dispose() }
}

function Ejecutar-Godot {
    param([string[]]$Opciones, [int]$Limite=90, [switch]$Interactivo, [switch]$SinPuente)
    $log = Join-Path $Local ("godot-" + [guid]::NewGuid().ToString('N') + '.log')
    $lista = @('--path',$Raiz,'--log-file',$log) + $Opciones
    $texto = Iniciar-ProcesoLocal -Binario (Buscar-Godot) -Argumentos $lista -Limite $Limite -Interactivo:$Interactivo -SinPuente:$SinPuente
    if (Test-Path -LiteralPath $log) {
        $registro = Get-Content -LiteralPath $log -Encoding UTF8 -Raw
        if (!$texto) { $texto = $registro }
        elseif ($registro -and !$texto.Contains($registro.Trim())) { $texto += [Environment]::NewLine + $registro }
    }
    $fallos = $texto -split '\r?\n' | Where-Object { $_ -match '(^|\s)(ERROR|SCRIPT ERROR|SHADER ERROR|Parse Error|Compile Error):' }
    if ($fallos) { throw "Error de Godot en $log. $($fallos -join ' ')" }
    if ($Interactivo) { Write-Host "Registro $log" }
    return $texto
}

function Obtener-Escena([string]$Escena) {
    $nombre = $Escena -replace '^res://',''
    if ([IO.Path]::IsPathRooted($nombre)) { $ruta = $nombre } else { $ruta = Join-Path $Raiz $nombre }
    $ruta = (Resolve-Path -LiteralPath $ruta).Path
    if (!$ruta.StartsWith($Raiz+'\',[StringComparison]::OrdinalIgnoreCase) -or $ruta -notmatch '\.(tscn|scn)$') {
        throw 'La escena debe pertenecer al proyecto'
    }
    return 'res://' + $ruta.Substring($Raiz.Length+1).Replace('\','/')
}

function Nueva-Salida([string]$Grupo,[string]$Escena,[string]$Nombre,[string]$Extension) {
    $dir = Join-Path $Raiz "captures\$Grupo"
    [void][IO.Directory]::CreateDirectory($dir)
    $base = [IO.Path]::GetFileNameWithoutExtension($Escena)
    $archivo = "$(Get-Date -Format yyyyMMdd_HHmmss_fff)_" + $base + "_$Nombre.$Extension"
    $ruta = Join-Path $dir $archivo
    if (Test-Path -LiteralPath $ruta) { throw 'Ya existe la salida' }
    return $ruta
}

function Verificar-Imagen([string]$Archivo,[int]$Ancho,[int]$Alto) {
    Add-Type -AssemblyName System.Drawing
    if (!(Test-Path -LiteralPath $Archivo -PathType Leaf)) { throw "Falta PNG $Archivo" }
    $bmp = [Drawing.Bitmap]::FromFile($Archivo)
    try {
        if ($bmp.Width -ne $Ancho -or $bmp.Height -ne $Alto) { throw "Resolucion inesperada $($bmp.Width)x$($bmp.Height)" }
        $niveles = @{}
        for ($y=0; $y -lt $Alto; $y+=[Math]::Max(1,[int]($Alto/80))) {
            for ($x=0; $x -lt $Ancho; $x+=[Math]::Max(1,[int]($Ancho/120))) {
                $c = $bmp.GetPixel($x,$y)
                if ($c.A -gt 0 -and ($c.R+$c.G+$c.B) -gt 0) { $niveles[$c.ToArgb()] = 1 }
            }
        }
        if ($niveles.Count -lt 2) { throw 'PNG negro, transparente o uniforme' }
        Write-Host "PNG ${Ancho}x${Alto}, colores visibles muestreados $($niveles.Count)"
    } finally { $bmp.Dispose() }
}
