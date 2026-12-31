param(
    [ValidateSet('Juego','Barrio','Laboratorio','Validar','Capturas','Benchmark','Galeria','Interaccion')][string]$Modo='Barrio',
    [ValidateSet('antes','despues')][string]$Revision='despues',
    [ValidateRange(1,999)][int]$Pasada=1,
    [switch]$Grafica,
    [switch]$PasoFijo
)
. "$PSScriptRoot\Comun.ps1"

# Godot usa APPDATA en Windows. Separar preferencias, guardados y autoguardados.
$perfilOriginal = $env:APPDATA
$env:APPDATA = Join-Path $Local 'perfil-02e-vial'
[void][IO.Directory]::CreateDirectory($env:APPDATA)
try {
    $laboratorio = 'res://scenes/02e_vial/LaboratorioVial.tscn'
    $opcionesGraficas = @('--rendering-method','forward_plus')
    switch ($Modo) {
        'Juego' {
            Ejecutar-Godot -Opciones ($opcionesGraficas + 'res://scenes/main/rural.tscn') -Interactivo -SinPuente
        }
        'Barrio' {
            Ejecutar-Godot -Opciones ($opcionesGraficas + @('res://scenes/main/rural.tscn','--','barrio-02c')) -Interactivo -SinPuente
        }
        'Laboratorio' {
            Ejecutar-Godot -Opciones ($opcionesGraficas + $laboratorio) -Interactivo -SinPuente
        }
        'Validar' {
            & "$PSScriptRoot\Validar-Proyecto.ps1" -Grafica:$Grafica
            $pruebas = [ordered]@{
                'res://tests/02e_vial/vial_geometria.gd' = '02E_VIAL_GEOMETRIA_FALLOS=0'
                'res://tests/02e_vial/miniaturas_02e_1.gd' = 'MINIATURAS_02E_1_FALLOS=0'
                'res://tests/02e_vial/preview_altura.gd' = '02E_PREVIEW_ALTURA_OK'
                'res://tests/02e_vial/laboratorio_entrada.gd' = 'LABORATORIO_VIAL_UI_OK'
                'res://tests/02e_herramientas/entrada_mundo.gd' = 'GESTOR_02E_OK'
                'res://tests/02e_herramientas/integracion_02e4.gd' = 'INTEGRACION_02E4 fallos=0'
            }
            foreach ($prueba in $pruebas.Keys) {
                $salida = Ejecutar-Godot -Opciones @('--headless','--script',$prueba) -Limite 130 -SinPuente
                if ($salida -notmatch $pruebas[$prueba]) { throw "Prueba incompleta $prueba. $salida" }
                $salida -split '\r?\n' | Where-Object { $_ -match $pruebas[$prueba] -or $_ -match '^GESTOR_02E_RESULTADO|^02E_1_CORREDOR' } | Select-Object -Unique
            }
        }
        'Interaccion' {
            $opciones = @('--headless','--script','res://tests/02e_herramientas/entrada_mundo.gd')
            if ($Grafica) {
                $opciones = $opcionesGraficas + @('--resolution','1920x1080','--borderless','--script',
                    'res://tests/02e_herramientas/entrada_mundo.gd','--','captura')
            }
            Ejecutar-Godot -Opciones $opciones -Limite 150 -SinPuente
        }
        'Galeria' {
            & "$Raiz\tests\02e_vial\captura_galeria.ps1" -Pasada $Pasada
        }
        default {
            if ($Revision -eq 'antes') {
                $actual = git -C $Raiz rev-parse --short=7 HEAD
                if ($actual -ne 'e5767da') { throw 'Usa una copia de e5767da para repetir la referencia de 02E-A.' }
            }
            $opciones = $opcionesGraficas + @('--resolution','1920x1080','--borderless','--disable-vsync','--script',
                'res://tests/02e_vial/captura_02e_1.gd','--',$Modo.ToLowerInvariant(),$Revision,[string]$Pasada)
            if ($Modo -eq 'Benchmark' -and $PasoFijo) { $opciones += 'fijo' }
            $salida = Ejecutar-Godot -Opciones $opciones -Limite 240 -SinPuente
            $salida -split '\r?\n' | Where-Object { $_ -match '^(CAPTURA_VIAL|METRICA_VIAL|EQUIPO_VIAL|WARNING)' } | Select-Object -Unique
        }
    }
} finally {
    $env:APPDATA = $perfilOriginal
}
