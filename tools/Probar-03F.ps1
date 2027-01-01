param(
    [ValidateSet('Barrio','Animaciones','Inteligencia','Obstaculos','Multitudes','Cruces',
        'RutasDinamicas','Personalidades','Inspector','Validar','Benchmark','Capturas','Galeria')]
    [string]$Modo = 'Barrio',
    [ValidateRange(0,1000)]
    [int]$Poblacion = 50,
    [ValidateSet(1,2,5)]
    [int]$Velocidad = 1,
    [string]$Salida = '',
    [switch]$SinAbrir,
    [switch]$Prolongada
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Comun.ps1')

$evidencia = if ($Salida) {
    $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Salida)
} else { Join-Path $Local '03f' }
[void][IO.Directory]::CreateDirectory($evidencia)
$perfilAnterior03f = $env:APPDATA
$env:APPDATA = Join-Path $Local 'perfil-pruebas-03f'
[void][IO.Directory]::CreateDirectory($env:APPDATA)
$motor03f = Buscar-Godot

function Ejecutar-03F {
    param([string]$Nombre, [string[]]$Argumentos, [int]$Limite = 180)
    $archivo = Join-Path $evidencia "$Nombre.log"
    $argsMotor = @('--path',$Raiz,'--log-file',$archivo) + $Argumentos
    $resultado = Iniciar-ProcesoLocal -Binario $motor03f -Argumentos $argsMotor -Limite $Limite -SinPuente
    $fallos = $resultado -split '\r?\n' | Where-Object {
        $_ -match '(^|\s)(ERROR|SCRIPT ERROR|SHADER ERROR|Parse Error|Compile Error):' -and
        $_ -notmatch '^ERROR: Failed to read the root certificate store\.$'
    }
    Write-Output $resultado
    if ($fallos) { throw "Errores en $archivo" }
}

$grafica = @('--rendering-method','forward_plus','--rendering-driver','vulkan','--windowed','--resolution','1280x720')
$barrio = 'res://scenes/laboratories/multitudes/BarrioMultitudes.tscn'

try {
    if ($Modo -eq 'Cruces' -and $Prolongada) {
        Ejecutar-03F -Nombre 'cruce-masivo' -Argumentos @('--headless','--script',
            'res://tests/multitudes/cruce_masivo_03f.gd','--','barrio-02c') -Limite 125
        return
    }
    switch ($Modo) {
        'Validar' {
            $pruebas = [ordered]@{
                'locomocion' = 'res://tests/humanos_v1/locomocion_fisica_03f.gd'
                'orientacion' = 'res://tests/multitudes/test_orientacion_humanos_v1.gd'
                'desvio' = 'res://tests/multitudes/desvio_local_03f.gd'
                'escenarios' = 'res://tests/multitudes/escenarios_03f.gd'
                'limbo' = 'res://tests/multitudes/limbo_03f.gd'
                'inteligencia' = 'res://tests/multitudes/inteligencia_03f.gd'
                'integracion' = 'res://tests/multitudes/integracion_03f.gd'
                'regresiones' = 'res://tests/multitudes/suite_regresiones_03a2.gd'
            }
            foreach ($nombre in $pruebas.Keys) {
                Ejecutar-03F -Nombre $nombre -Argumentos @('--headless','--script',$pruebas[$nombre])
            }
            if ($Prolongada) {
                Ejecutar-03F -Nombre 'resistencia' -Argumentos @('--headless','--script',
                    'res://tests/multitudes/resistencia_03f.gd','--','barrio-02c') -Limite 200
            }
        }
        'Animaciones' {
            $visual = Join-Path $evidencia 'animaciones'
            Ejecutar-03F -Nombre 'animaciones' -Argumentos ($grafica +
                @('--fixed-fps','60','--script','res://tests/humanos_v1/secuencia_03f.gd','--','--salida',$visual,'--secuencias'))
            Write-Host "Secuencias en $visual"
        }
        'Capturas' {
            $visual = Join-Path $evidencia 'animaciones'
            Ejecutar-03F -Nombre 'animaciones' -Argumentos ($grafica +
                @('--fixed-fps','60','--script','res://tests/humanos_v1/secuencia_03f.gd','--','--salida',$visual,'--secuencias'))
            $barrios = Join-Path $evidencia 'barrio'
            Ejecutar-03F -Nombre 'barrio-capturas' -Argumentos ($grafica +
                @('--script','res://tests/multitudes/capturas_03f.gd','--','barrio-02c',"--poblacion=$Poblacion",
                  "--velocidad=$Velocidad",'--salida',$barrios)) -Limite 160
            python (Join-Path $PSScriptRoot 'galeria_03f.py') $evidencia
            if ($LASTEXITCODE) { throw 'No se pudo generar galeria' }
        }
        'Galeria' {
            python (Join-Path $PSScriptRoot 'galeria_03f.py') $evidencia
            if ($LASTEXITCODE) { throw 'No se pudo generar galeria' }
            if (!$SinAbrir) { Start-Process (Join-Path $evidencia 'galeria.html') }
        }
        'Benchmark' {
            $conteos = if ($PSBoundParameters.ContainsKey('Poblacion')) { "$Poblacion" } else { '10,50,100,250,500,1000' }
            $archivo = Join-Path $evidencia "benchmark-03f-x$Velocidad.json"
            Ejecutar-03F -Nombre "benchmark-03f-x$Velocidad" -Argumentos ($grafica +
                @('--disable-vsync','--fixed-fps','60','--script','res://tests/multitudes/benchmark_03f.gd','--',
                  "--poblaciones=$conteos","--velocidad=$Velocidad","--salida=$archivo",'--perfil-poses')) -Limite 600
        }
        'Obstaculos' {
            Ejecutar-03F -Nombre 'desvio' -Argumentos @('--headless','--script','res://tests/multitudes/desvio_local_03f.gd')
            Ejecutar-03F -Nombre 'escenarios' -Argumentos @('--headless','--script','res://tests/multitudes/escenarios_03f.gd')
            Ejecutar-03F -Nombre 'integracion' -Argumentos @('--headless','--script','res://tests/multitudes/integracion_03f.gd')
        }
        default {
            $flags = switch ($Modo) {
                'Inteligencia' { '--modo-inspector' }
                'Multitudes' { '--modo-multitudes' }
                'Cruces' { '--modo-cruces' }
                'RutasDinamicas' { '--modo-expansion' }
                'Personalidades' { '--modo-inspector' }
                'Inspector' { '--modo-inspector' }
            }
            $lista = $grafica + @($barrio,'--','barrio-02c',"--poblacion=$Poblacion","--velocidad=$Velocidad")
            if ($flags) { $lista += $flags }
            Ejecutar-Godot -Opciones $lista -Interactivo -SinPuente
        }
    }
} finally {
    $env:APPDATA = $perfilAnterior03f
}
