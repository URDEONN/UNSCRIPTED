param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('Barrio','Multitudes','Cruces','Expansion','Zoom','Validar','Benchmark','Capturas','Galeria')]
    [string]$Modo,
    [ValidateSet(0,10,25,50,100,250,500)]
    [int]$Poblacion = 50
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Comun.ps1')

$perfilOriginal = $env:APPDATA
$env:APPDATA = Join-Path $Local 'perfil-03a2-multitudes'
[void][IO.Directory]::CreateDirectory($env:APPDATA)

try {
    $escenaBarrio = 'res://scenes/laboratories/multitudes/BarrioMultitudes.tscn'
    $opcionesGraficas = @('--rendering-method', 'forward_plus')

    switch ($Modo) {
        'Barrio' {
            Write-Host "Abriendo Barrio Real de UNSCRIPTED (03A.2 + Humanos V1.1) con $Poblacion habitantes..."
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escenaBarrio, '--', 'barrio-02c', "--poblacion=$Poblacion")) -Interactivo -SinPuente
        }
        'Multitudes' {
            $popM = if ($Poblacion -lt 100) { 100 } else { $Poblacion }
            Write-Host "Abriendo escenario interactivo de Multitudes ($popM habitantes, radios visibles)..."
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escenaBarrio, '--', 'barrio-02c', "--poblacion=$popM", '--modo-multitudes')) -Interactivo -SinPuente
        }
        'Cruces' {
            Write-Host 'Abriendo escenario interactivo de Cruces Vehiculares y Arbitraje...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escenaBarrio, '--', 'barrio-02c', "--poblacion=$Poblacion", '--modo-cruces')) -Interactivo -SinPuente
        }
        'Expansion' {
            Write-Host 'Abriendo escenario interactivo de Expansion Urbana Dinamica (F05)...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escenaBarrio, '--', 'barrio-02c', "--poblacion=$Poblacion", '--modo-expansion')) -Interactivo -SinPuente
        }
        'Zoom' {
            Write-Host 'Ejecutando prueba grafica de ciclos de Zoom (0, 50, 100, 250 Humanos V1.1)...'
            $s = Ejecutar-Godot -Opciones ($opcionesGraficas + @('--windowed', '--resolution', '1280x720', '--disable-vsync', '--script', 'res://tests/multitudes/benchmark_zoom_03a2.gd')) -Limite 240 -SinPuente
            Write-Host $s
        }
        'Validar' {
            Write-Host '1/2 Ejecutando suite de regresiones R01..R35 (Sprint 03A.2)...'
            $s1 = Ejecutar-Godot -Opciones @('--headless', '--script', 'res://tests/multitudes/suite_regresiones_03a2.gd') -Limite 180 -SinPuente
            Write-Host $s1

            Write-Host '2/2 Verificando orientacion y contratos de Humanos V1.1...'
            $s2 = Ejecutar-Godot -Opciones @('--headless', '--script', 'res://tests/multitudes/test_orientacion_humanos_v1.gd') -Limite 90 -SinPuente
            Write-Host $s2
        }
        'Benchmark' {
            Write-Host 'Ejecutando benchmark grafico real 03A.2 (Humanos V1.1 + Zoom + 0/25/50/100/250)...'
            $s = Ejecutar-Godot -Opciones ($opcionesGraficas + @('--windowed', '--resolution', '1280x720', '--disable-vsync', '--script', 'res://tests/multitudes/benchmark_zoom_03a2.gd', '--', '--completo')) -Limite 240 -SinPuente
            Write-Host $s
        }
        'Capturas' {
            Write-Host 'Generando capturas reales del motor Godot (Humanos V1.1 + 50/100 habitantes) en captures/03a2_multitudes/...'
            $s = Ejecutar-Godot -Opciones ($opcionesGraficas + @('--windowed', '--resolution', '1280x720', '--script', 'res://tests/multitudes/capturas_03a2.gd')) -Limite 240 -SinPuente
            Write-Host $s
        }
        'Galeria' {
            $galeria = Join-Path $Raiz 'captures\03a2_multitudes\galeria.html'
            if (!(Test-Path -LiteralPath $galeria -PathType Leaf)) {
                throw "No existe $galeria. Ejecuta primero: .\tools\Probar-03A2.ps1 -Modo Capturas"
            }
            Start-Process $galeria
        }
    }
} finally {
    $env:APPDATA = $perfilOriginal
}
