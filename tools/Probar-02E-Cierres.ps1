param(
    [Parameter(Position=0)]
    [ValidateSet('Constructor','Laboratorio','Pendientes','Catalogo','Interaccion','Validar','Demo','CapTuras')]
    [string]$Modo = 'Constructor'
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Comun.ps1"

$escena = 'res://scenes/02e_cierres/ConstructorCierres.tscn'

if ($Modo -eq 'Validar') {
    & "$PSScriptRoot\Validar-Proyecto.ps1"
    foreach ($prueba in '02e_cierres/check', '02e_cierres/rendimiento', '02e_cierres/interaccion') {
        $salida = Ejecutar-Godot -Opciones @('--headless','--script',"res://tests/$prueba.gd") -SinPuente -Limite 300
        $salida -split '\r?\n' | Where-Object { $_ -match 'FALLOS[= ]|RENDIMIENTO largo|INTERACCION_02E1' } | Select-Object -Unique
    }
    return
}

if ($Modo -eq 'Interaccion') {
    # Prueba de interacción real headless (Input.parse_input_event sobre la
    # escena gráfica completa). Lenta: genera el mundo rural una vez.
    $salida = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/02e_cierres/interaccion.gd') -SinPuente -Limite 300
    $salida -split '\r?\n' | Where-Object { $_ -match 'OK   |FALLO|INTERACCION_02E1|SCRIPT ERROR' } | Select-Object -Unique
    return
}

if ($Modo -eq 'Demo' -or $Modo -eq 'CapTuras') {
    # Demostración gráfica: catálogo, pendientes, accesos y panel (9 PNG).
    $salida = Ejecutar-Godot -Opciones @('--script','res://tests/02e_cierres/capturas.gd') -Limite 300
    $salida -split '\r?\n' | Where-Object { $_ -match 'CAPTURA|CIERRES_02E_CAPTURAS_OK|ENTORNO' } | Select-Object -Unique
    return
}

# Escena de laboratorio de materiales: misma escena real con el constructor
# activo y el primer elemento seleccionado, en una zona plana visible.
if (!(Test-Path -Path "$Raiz\.godot\imported\InterVariable.ttf-*.fontdata")) {
    [void](Ejecutar-Godot -Opciones @('--headless','--import') -SinPuente -Limite 180)
}

$argumentos = switch ($Modo) {
    'Constructor'  { @($escena, '--', '--cierres') }
    'Laboratorio'  { @($escena, '--', '--cierres') }
    'Catalogo'     { @($escena, '--', '--cierres', '--catalogo') }
    'Pendientes'   { @($escena) }
}
[void](Ejecutar-Godot -Opciones $argumentos -Interactivo -SinPuente)
