param(
    [Parameter(Position=0)]
    [ValidateSet('Barrio','Juego','Taller','Validar')]
    [string]$Modo = 'Barrio'
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Comun.ps1"

if ($Modo -eq 'Validar') {
    $perfilAnterior = $env:APPDATA
    $env:APPDATA = Join-Path $Local 'perfil-validacion'
    try {
        [void][IO.Directory]::CreateDirectory($env:APPDATA)
        & "$PSScriptRoot\Validar-Proyecto.ps1"
        foreach ($prueba in 'viviendas_02d_check', 'distribucion_perfiles_vehiculos',
                'vehiculos_v2/auditar_base', 'conduccion') {
            $salida = Ejecutar-Godot -Opciones @('--headless','--script',"res://tests/$prueba.gd") -SinPuente -Limite 180
            $salida -split '\r?\n' | Where-Object { $_ -match '_OK|FALLOS[= ]' } | Select-Object -Unique
        }
        $barrio = @('--headless','--script','res://tests/compatibilidad_integracion_02d.gd','--','barrio-02c')
        $salida = Ejecutar-Godot -Opciones $barrio -SinPuente -Limite 180
        $salida -split '\r?\n' | Where-Object { $_ -match '^INTEGRACION_02D_FALLOS=' } | Select-Object -Unique
    } finally {
        $env:APPDATA = $perfilAnterior
    }
    return
}

if (!(Test-Path -Path "$Raiz\.godot\imported\InterVariable.ttf-*.fontdata")) {
    [void](Ejecutar-Godot -Opciones @('--headless','--import') -SinPuente -Limite 180)
}

$opciones = switch ($Modo) {
    'Barrio' { 'res://scenes/main/rural.tscn', '--', 'barrio-02c' }
    'Taller' { 'res://scenes/laboratories/TallerVehicular.tscn' }
    'Juego'  { 'res://scenes/main/rural.tscn' }
}
[void](Ejecutar-Godot -Opciones $opciones -Interactivo -SinPuente)
