param(
    [ValidateSet('Jugar','Barrio','Laboratorio','Miniaturas','Galeria','Capturas','Comparar','Pruebas','Regresion','Rendimiento','Validar','Partidas')]
    [string]$Modo='Jugar',
    [switch]$Forzar,
    [string]$Referencias='',
    [string]$CarpetaPartidas=(Join-Path $env:APPDATA 'Godot\app_userdata\UNSCRIPTED\saves')
)
. "$PSScriptRoot\Comun.ps1"
$salida = Join-Path $Local 'captures\sprint_02b3'
$argumentos = @('--disable-vsync','--borderless','--resolution','1920x1080')
function Invoke-PruebaUI([string[]]$Lista,[string]$Marca,[string]$Nombre) {
    $texto = Ejecutar-Godot -Opciones $Lista -SinPuente -Limite 300
    $texto | Set-Content -LiteralPath (Join-Path $salida "$Nombre.log") -Encoding UTF8
    if (!$texto.Contains($Marca)) { throw "Falta $Marca en $Nombre.log" }
    $texto -split '\r?\n' | Where-Object { $_ -match '^([A-Z_0-9]+_OK|UI |CICLOS |COPIA |UI_METRICA |PAUSA_US |\[vr-diff\])' } | Select-Object -Unique
}

function New-ComparacionesUI {
    Add-Type -AssemblyName System.Drawing
    $dir = Join-Path $salida 'comparisons'
    [void][IO.Directory]::CreateDirectory($dir)
    $ref = $Referencias
    if (!$ref) {
        $imagen = Get-ChildItem -LiteralPath $Raiz -Recurse -Filter '01_Pausa.png' -File | Select-Object -First 1
        if ($imagen) { $ref = $imagen.DirectoryName }
    }
    $nombres = @('01_Pausa','02_Construccion','03_Laboratorio','04_Monitor','05_Compacto')
    $capturas = @('pausa','vias','lab','monitor','compacto')
    $total = 0
    foreach ($i in 0..4) {
        $nombre = $capturas[$i]
        $antes = if ($i -eq 4) { 'normal' } else { $nombre }
        $archivos = @("$salida\before\$antes.png","$ref\$($nombres[$i]).png","$salida\after\$nombre.png")
        if (!(Test-Path -LiteralPath $archivos[2])) { throw "Ejecuta Capturas primero. Falta $nombre" }
        $rotulos = @('02B.2','Referencia privada','02B.3')
        if ($i -eq 4) { $rotulos[0] += ' (sin modo compacto)' }
        $bmp = New-Object System.Drawing.Bitmap 2880,578
        $g = [Drawing.Graphics]::FromImage($bmp)
        $fuente = New-Object System.Drawing.Font 'Arial',14
        try {
            $g.Clear([Drawing.Color]::FromArgb(32,33,35))
            $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            foreach ($k in 0..2) {
                $x = 960*$k
                $g.DrawString($rotulos[$k],$fuente,[Drawing.Brushes]::White,($x+12),6)
                if (($k -eq 1 -and !$ref) -or !(Test-Path -LiteralPath $archivos[$k])) {
                    $g.DrawString('Sin imagen local',$fuente,[Drawing.Brushes]::Gray,($x+300),285)
                    continue
                }
                $img = [Drawing.Image]::FromFile($archivos[$k])
                try { $g.DrawImage($img,$x,38,960,540) } finally { $img.Dispose() }
                $total++
            }
            $bmp.Save("$dir\$nombre.png",[Drawing.Imaging.ImageFormat]::Png)
        } finally { $fuente.Dispose(); $g.Dispose(); $bmp.Dispose() }
    }
    Write-Host "$total/15 imagenes de origen. Comparativas privadas en $dir"
}

function Test-MundosUI {
    $serie = [guid]::NewGuid().ToString('N')
    $verificar = @{}
    try {
        foreach ($caso in 'A','B','C') {
            $origen = Join-Path $CarpetaPartidas "$caso.uns"
            if (!(Test-Path -LiteralPath $origen)) {
                $resultado = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/buscar_02b1.gd','--',$CarpetaPartidas,$caso) -SinPuente
                if ($resultado -notmatch '(?m)^CASO ([^\r\n]+)') { throw "Falta la copia $caso" }
                $origen = Join-Path $CarpetaPartidas $Matches[1]
            }
            $d = Join-Path $salida "privadas\$serie\$caso"
            [void][IO.Directory]::CreateDirectory($d)
            $verificar[$origen] = (Get-FileHash -LiteralPath $origen).Hash
            Copy-Item -LiteralPath $origen -Destination "$d\origen.uns"
            if ((Get-FileHash -LiteralPath "$d\origen.uns").Hash -ne $verificar[$origen]) { throw 'Copia incorrecta' }
            if (Test-Path -LiteralPath "$origen.png") { Copy-Item -LiteralPath "$origen.png" -Destination "$d\origen.uns.png" }
        }
        foreach ($fase in 'escribir','leer') {
            Invoke-PruebaUI ($argumentos+@('--script','res://tests/partidas_ui_02b3.gd','--',$serie,$fase)) 'PERSISTENCIA_UI_02B3_OK 3' "privadas\$serie\$fase"
        }
    } finally {
        foreach ($f in $verificar.Keys) {
            if ((Get-FileHash -LiteralPath $f).Hash -ne $verificar[$f]) { throw "Cambio el original $f" }
        }
    }
}

if ($Modo -in 'Jugar','Barrio','Laboratorio') {
    $escenas = @{Jugar='';Barrio='scenes/main/Barrio02B1.tscn';Laboratorio='scenes/laboratories/EnvironmentLab.tscn'}
    & "$PSScriptRoot\Iniciar-Unscripted.ps1" -Escena $escenas[$Modo]
    return
}
[void][IO.Directory]::CreateDirectory($salida)
Write-Host "Resultados locales en $salida"
if ($Modo -eq 'Comparar') { New-ComparacionesUI; return }
if (!(Test-Path -Path "$Raiz\.godot\imported\InterVariable.ttf-*.fontdata")) {
    Ejecutar-Godot -Opciones @('--headless','--import') -SinPuente -Limite 180 | Out-Null
}
if ($Modo -eq 'Galeria') {
    Ejecutar-Godot -Opciones @('--script','res://tests/galeria_02b3.gd') -Interactivo -SinPuente
    return
}
if ($Modo -eq 'Miniaturas') {
    $op = @('--disable-vsync','--resolution','512x512','res://scenes/laboratories/PreviewLab.tscn')
    if ($Forzar) { $op += @('--','forzar') }
    Invoke-PruebaUI $op 'PREVIEWLAB_02B3_OK' 'previewlab'
    Ejecutar-Godot -Opciones @('--headless','--import') -SinPuente -Limite 180 | Out-Null
}
if ($Modo -in 'Pruebas','Capturas','Validar') {
    $op = $argumentos+@('--script','res://tests/ui_02b3.gd')
    if ($Modo -ne 'Pruebas') { $op += @('--','capturas') }
    Invoke-PruebaUI $op 'UI_02B3_OK' 'interfaz'
    $op = $argumentos+@('--script','res://tests/galeria_02b3.gd','--','foto')
    Invoke-PruebaUI $op 'MINIATURAS_02B3_OK' 'galeria'
    Invoke-PruebaUI ($op+@('repetir')) 'MINIATURAS_02B3_OK' 'repeticion'
    $dir = 'res://.local/captures/sprint_02b3/after'
    Invoke-PruebaUI @('--headless','--script','res://tests/comparar_ui.gd','--','--a',"$dir/catalogo.png",'--b',"$dir/repeticion.png",'--out',"$dir/diferencias.png",'--threshold','0') '-> PASS' 'diferencias'
}
if ($Modo -eq 'Partidas') { Test-MundosUI }
if ($Modo -in 'Regresion','Validar') { & "$PSScriptRoot\Sprint-02B2.ps1" Validar }
if ($Modo -eq 'Rendimiento') {
    foreach ($i in 1..2) {
        Invoke-PruebaUI ($argumentos+@('--script','res://tests/perfil_02b3.gd','--','despues')) 'RENDIMIENTO_UI_02B3_OK' "perfil$i"
    }
}
