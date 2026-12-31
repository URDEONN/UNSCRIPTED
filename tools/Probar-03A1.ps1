param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('Barrio','Laboratorio','Humanos','Validar','Benchmark','Capturas','Galeria')]
    [string]$Modo,
    [ValidateSet(0,10,25,50,100,250,500)]
    [int]$Poblacion = 50
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Comun.ps1')

# Perfil aislado para no modificar preferencias ni guardados personales del propietario.
$perfilOriginal = $env:APPDATA
$env:APPDATA = Join-Path $Local 'perfil-03a1-multitudes'
[void][IO.Directory]::CreateDirectory($env:APPDATA)

try {
    $escenaBarrio = 'res://scenes/laboratories/multitudes/BarrioMultitudes.tscn'
    $escenaLabPeatones = 'res://scenes/laboratories/peatones/PeatonesLab.tscn'
    $escenaLabHumanos = 'res://scenes/laboratories/humanos_v1/HumanosV1Lab.tscn'
    $opcionesGraficas = @('--rendering-method', 'forward_plus')

    switch ($Modo) {
        'Barrio' {
            Write-Host "Abriendo Barrio Real de UNSCRIPTED con $Poblacion humanos (P: panel tecnico)..."
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escenaBarrio, '--', 'barrio-02c', "--poblacion=$Poblacion")) -Interactivo -SinPuente
        }
        'Laboratorio' {
            Write-Host 'Abriendo Laboratorio Peatonal 03A (depuracion)...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escenaLabPeatones, '--', '--modo-lab')) -Interactivo -SinPuente
        }
        'Humanos' {
            Write-Host 'Abriendo Laboratorio de Humanos V1 (Devin)...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escenaLabHumanos)) -Interactivo -SinPuente
        }
        'Validar' {
            Write-Host '1/3 Ejecutando prueba de orientacion Humanos V1...'
            $s1 = Ejecutar-Godot -Opciones @('--headless', '--script', 'res://tests/multitudes/test_orientacion_humanos_v1.gd') -Limite 90 -SinPuente
            Write-Host $s1

            Write-Host '2/3 Ejecutando suite de regresion P01..P20 (Sprint 03A)...'
            $s2 = Ejecutar-Godot -Opciones @('--headless', '--script', 'res://tests/peatones/suite_peatones.gd') -Limite 120 -SinPuente
            Write-Host $s2

            Write-Host '3/3 Ejecutando suite de aceptacion M01..M32 (Sprint 03A.1)...'
            $s3 = Ejecutar-Godot -Opciones @('--headless', '--script', 'res://tests/multitudes/suite_multitudes_03a1.gd') -Limite 180 -SinPuente
            Write-Host $s3
        }
        'Benchmark' {
            Write-Host 'Ejecutando benchmark grafico real de multitudes (0, 25, 50, 100, 250, 500 humanos)...'
            $s = Ejecutar-Godot -Opciones ($opcionesGraficas + @('--windowed', '--resolution', '1280x720', '--disable-vsync', '--script', 'res://tests/multitudes/benchmark_multitudes_03a1.gd')) -Limite 240 -SinPuente
            Write-Host $s
        }
        'Capturas' {
            Write-Host 'Generando 14 capturas reales del motor Godot en captures/03a1_multitudes/...'
            $s = Ejecutar-Godot -Opciones ($opcionesGraficas + @('--windowed', '--resolution', '1280x720', '--script', 'res://tests/multitudes/capturas_03a1.gd')) -Limite 240 -SinPuente
            Write-Host $s
            $dir = Join-Path $Raiz 'captures\03a1_multitudes'
            $galeria = Join-Path $dir 'galeria.html'
            if (Test-Path -LiteralPath $galeria) {
                Write-Host "Galeria HTML generada: $galeria"
            }
        }
        'Galeria' {
            $galeria = Join-Path $Raiz 'captures\03a1_multitudes\galeria.html'
            if (!(Test-Path -LiteralPath $galeria -PathType Leaf)) {
                throw "No existe $galeria. Ejecuta primero: .\tools\Probar-03A1.ps1 -Modo Capturas"
            }
            Start-Process $galeria
        }
    }
} finally {
    $env:APPDATA = $perfilOriginal
}
