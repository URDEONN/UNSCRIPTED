param(
    [Parameter(Mandatory=$true)]
    [ValidateSet(
        'Barrio',
        'Control',
        'Interiores',
        'CasaPequena',
        'CasaFamiliar',
        'DosPisos',
        'CasaPersonalizada',
        'Interacciones',
        'Conduccion',
        'Validar',
        'Benchmark',
        'Capturas',
        'Galeria',
        'Laboratorio3D'
    )]
    [string]$Modo,
    [ValidateSet(0,10,25,50,100,250,500)]
    [int]$Poblacion = 50
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Comun.ps1')

$perfilOriginal = $env:APPDATA
$env:APPDATA = Join-Path $Local 'perfil-03d-interiores'
[void][IO.Directory]::CreateDirectory($env:APPDATA)

try {
    $escena03D = 'res://scenes/laboratories/interiores/BarrioInteriores03D.tscn'
    $opcionesGraficas = @('--rendering-method', 'forward_plus')

    switch ($Modo) {
        'Barrio' {
            Write-Host "Abriendo Barrio Real 03D (Control de Ciudadanos + Interiores + Humanos V1.1) con $Poblacion habitantes..."
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escena03D, '--', 'barrio-02c', "--poblacion=$Poblacion", '--modo-03d=barrio')) -Interactivo -SinPuente
        }
        'Control' {
            Write-Host 'Abriendo Barrio Real 03D en modo Control Directo de Ciudadano (WASD, Shift, Ctrl, Espacio, C, V)...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escena03D, '--', 'barrio-02c', "--poblacion=$Poblacion", '--modo-03d=control')) -Interactivo -SinPuente
        }
        'Interiores' {
            Write-Host 'Abriendo Barrio Real 03D en modo Inspeccion Isometrica de Interiores ([I] Techo, [PgUp/PgDn] Piso)...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escena03D, '--', 'barrio-02c', "--poblacion=$Poblacion", '--modo-03d=interiores')) -Interactivo -SinPuente
        }
        'CasaPequena' {
            Write-Host 'Abriendo escenario jugable frente a Vivienda Pequena de 1 Piso...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escena03D, '--', 'barrio-02c', "--poblacion=$Poblacion", '--modo-03d=casa_pequena')) -Interactivo -SinPuente
        }
        'CasaFamiliar' {
            Write-Host 'Abriendo escenario jugable frente a Vivienda Familiar de 1 Piso con Garaje...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escena03D, '--', 'barrio-02c', "--poblacion=$Poblacion", '--modo-03d=casa_familiar')) -Interactivo -SinPuente
        }
        'DosPisos' {
            Write-Host 'Abriendo escenario jugable frente a Vivienda de Dos Pisos con Escalera...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escena03D, '--', 'barrio-02c', "--poblacion=$Poblacion", '--modo-03d=dos_pisos')) -Interactivo -SinPuente
        }
        'CasaPersonalizada' {
            Write-Host 'Abriendo escenario jugable frente a Vivienda Personalizada 02E...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escena03D, '--', 'barrio-02c', "--poblacion=$Poblacion", '--modo-03d=casa_personalizada')) -Interactivo -SinPuente
        }
        'Interacciones' {
            Write-Host 'Abriendo escenario jugable dentro de Living amueblado ([E] Sentarse, Luces, Refrigerador, TV, Camas)...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escena03D, '--', 'barrio-02c', "--poblacion=$Poblacion", '--modo-03d=interacciones')) -Interactivo -SinPuente
        }
        'Conduccion' {
            Write-Host 'Abriendo escenario jugable de Conduccion desde Ciudadano ([F] Entrar/Salir de vehiculo)...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @($escena03D, '--', 'barrio-02c', "--poblacion=$Poblacion", '--modo-03d=conduccion')) -Interactivo -SinPuente
        }
        'Validar' {
            Write-Host 'Ejecutando suite completa de aceptacion Sprint 03D (C01..C14 + I01..I20 = 34 pruebas fisicas)...'
            $s = Ejecutar-Godot -Opciones @('--headless', '--script', 'res://tests/interiores/suite_03d.gd', '--', 'barrio-02c') -Limite 240 -SinPuente
            Write-Host $s
        }
        'Benchmark' {
            Write-Host 'Ejecutando benchmark grafico real de Interiores y Control 03D (1, 10, 25 y 50 viviendas)...'
            $s = Ejecutar-Godot -Opciones ($opcionesGraficas + @('--windowed', '--resolution', '1280x720', '--disable-vsync', '--script', 'res://tests/interiores/benchmark_03d.gd', '--', 'barrio-02c')) -Limite 240 -SinPuente
            Write-Host $s
        }
        'Capturas' {
            Write-Host 'Generando capturas reales del motor Godot en captures/03d_interiores/...'
            $s = Ejecutar-Godot -Opciones ($opcionesGraficas + @('--windowed', '--resolution', '1280x720', '--script', 'res://tests/interiores/capturas_03d.gd', '--', 'barrio-02c')) -Limite 240 -SinPuente
            Write-Host $s
        }
        'Galeria' {
            $galeria = Join-Path $Raiz 'captures\03d_interiores\galeria.html'
            if (!(Test-Path -LiteralPath $galeria -PathType Leaf)) {
                throw "No existe $galeria. Ejecuta primero: .\tools\Probar-03D.ps1 -Modo Capturas"
            }
            Start-Process $galeria
        }
        'Laboratorio3D' {
            Write-Host 'Abriendo Laboratorio 3D de Mobiliario e Interiores (91 objetos procedurales 03E)...'
            Ejecutar-Godot -Opciones ($opcionesGraficas + @('res://scenes/laboratories/mobiliario_v1/MobiliarioLab.tscn')) -Interactivo -SinPuente
        }
    }
} finally {
    $env:APPDATA = $perfilOriginal
}
