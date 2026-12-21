param(
    [ValidateSet('Juego','Editor','Barrio','Laboratorio','Escala','Diagnostico','Pruebas','Validar','Perfil','Galeria','Videos','Resistencia')]
    [string]$Modo='Juego',
    [ValidateRange(1,3600)][int]$Segundos=600,
    [ValidateRange(0,4)][int]$Video=0,
    [switch]$Headless
)
. "$PSScriptRoot\Comun.ps1"
$dir = Join-Path $Local 'sprint_02a'
foreach ($grupo in 'diagnostics','captures','comparisons','videos','benchmarks','reports') {
    [void][IO.Directory]::CreateDirectory((Join-Path $dir $grupo))
}
function Invoke-PruebaUrbana([string]$Nombre,[string]$Marca,[string[]]$Parametros=@(),[int]$Limite=200) {
    $opciones = @('--disable-vsync','--resolution','1920x1080')
    if ($Nombre -eq 'resistencia_urbana') { $opciones += @('--max-fps','60') }
    if ($Headless -or $Nombre -eq 'red_urbana') { $opciones = @('--headless') }
    $opciones += @('--script',"res://tests/$Nombre.gd")
    if ($Parametros.Count) { $opciones += @('--') + $Parametros }
    $texto = Ejecutar-Godot -Opciones $opciones -Limite $Limite -SinPuente
    $texto | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $dir "diagnostics\$Nombre.log")
    if ($texto -notmatch $Marca) { throw "Prueba incompleta $Nombre" }
    Write-Host ($texto -split '\r?\n' | Where-Object { $_ -match "^$Marca" } | Select-Object -First 1)
}
if ($Headless -and $Modo -notin @('Validar','Pruebas','Resistencia')) { throw 'Este modo necesita ventana.' }
if ($Modo -in @('Galeria','Videos')) {
    $py = Join-Path $Local 'analisis\Scripts\python.exe'
    if (!(Test-Path -LiteralPath $py)) { $py = (Get-Command python -CommandType Application).Source }
    $convertir = Join-Path $PSScriptRoot 'reference_analysis\evidencia_urbana.py'
    & $py -c 'import cv2,numpy,imageio_ffmpeg'
    if ($LASTEXITCODE) { throw 'Faltan dependencias para capturas y video. Consulta docs/TESTING.md.' }
}
switch ($Modo) {
    'Diagnostico' { & "$PSScriptRoot\Diagnostico.ps1" }
    'Validar' {
        & "$PSScriptRoot\Validar-Proyecto.ps1" -Grafica:(!$Headless)
        Invoke-PruebaUrbana red_urbana RED_URBANA_OK
        Invoke-PruebaUrbana urbano URBANO_OK
        Write-Host 'SPRINT_02A_OK'
    }
    'Pruebas' {
        Invoke-PruebaUrbana red_urbana RED_URBANA_OK
        Invoke-PruebaUrbana urbano URBANO_OK
    }
    'Resistencia' { Invoke-PruebaUrbana resistencia_urbana RESISTENCIA_OK @("$Segundos") ($Segundos+100) }
    'Perfil' { Invoke-PruebaUrbana perfil_urbano PERFIL_OK @() 600 }
    'Galeria' {
        Invoke-PruebaUrbana galeria_urbana GALERIA_OK
        & $py $convertir
        if ($LASTEXITCODE) { throw 'Galeria no validada' }
    }
    'Videos' {
        $indices = 1..4
        if ($Video) { $indices = @($Video) }
        foreach ($i in $indices) {
            $bruto = Join-Path $dir ('videos\' + [guid]::NewGuid().ToString('N') + '.rgba')
            try {
                Invoke-PruebaUrbana video_urbano VIDEO_OK @("$i",$bruto) 650
                & $py $convertir $i $bruto
                if ($LASTEXITCODE) { throw "Video $i no validado" }
            } finally {
                if (Test-Path -LiteralPath $bruto) { Remove-Item -LiteralPath $bruto }
            }
        }
    }
    default {
        $escenas = @{Juego='main/rural';Editor='main/rural';Barrio='main/Barrio';Laboratorio='laboratories/UrbanLab';Escala='laboratories/Escala'}
        $opciones = @('--borderless','--resolution','1920x1080',"res://scenes/$($escenas[$Modo]).tscn")
        if ($Modo -eq 'Editor') { $opciones += @('--','editor') }
        Ejecutar-Godot -Opciones $opciones -Interactivo
    }
}
