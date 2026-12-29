param(
    [ValidateSet('Juego','Barrio','Laboratorio','Validar','Capturas','Benchmark','Galeria')][string]$Modo='Barrio',
    [ValidateSet('antes','despues')][string]$Revision='despues',
    [ValidateRange(1,999)][int]$Pasada=1
)
. "$PSScriptRoot\Comun.ps1"

# Godot usa APPDATA en Windows. Separar preferencias, guardados y autoguardados.
$perfilOriginal = $env:APPDATA
$env:APPDATA = Join-Path $Local 'perfil-02e-vial'
[void][IO.Directory]::CreateDirectory($env:APPDATA)
try {
    $laboratorio = 'res://scenes/02e_vial/LaboratorioVial.tscn'
    $grafica = @('--rendering-method','forward_plus')
    switch ($Modo) {
        'Juego' {
            Ejecutar-Godot -Opciones ($grafica + 'res://scenes/main/rural.tscn') -Interactivo -SinPuente
        }
        'Barrio' {
            Ejecutar-Godot -Opciones ($grafica + @('res://scenes/main/rural.tscn','--','barrio-02c')) -Interactivo -SinPuente
        }
        'Laboratorio' {
            Ejecutar-Godot -Opciones ($grafica + $laboratorio) -Interactivo -SinPuente
        }
        'Validar' {
            & "$PSScriptRoot\Validar-Proyecto.ps1" | Select-String -Pattern 'OK|SCRIPTS'
            $geometria = 'res://tests/02e_vial/vial_geometria.gd'
            Ejecutar-Godot -Opciones @('--headless','--script',$geometria) -Limite 100 -SinPuente
            $pruebaLaboratorio = 'res://tests/02e_vial/laboratorio_entrada.gd'
            $salida = Ejecutar-Godot -Opciones @('--headless','--script',$pruebaLaboratorio) -Limite 100 -SinPuente
            if ($salida -notmatch 'LABORATORIO_VIAL_UI_OK') { throw "Montaje vial incompleto. $salida" }
            $salida -split '\r?\n' | Where-Object { $_ -match '^LABORATORIO_VIAL_' } | Select-Object -Unique
        }
        'Galeria' {
            & "$Raiz\tests\02e_vial\captura_galeria.ps1" -Pasada $Pasada
        }
        default {
            $opciones = $grafica + @('--resolution','1920x1080','--borderless','--disable-vsync','--script',
                'res://tests/02e_vial/captura_evidencia.gd','--',$Modo.ToLowerInvariant(),$Revision,[string]$Pasada)
            $salida = Ejecutar-Godot -Opciones $opciones -Limite 240 -SinPuente
            $salida -split '\r?\n' | Where-Object { $_ -match '^(CAPTURA_VIAL|METRICA_VIAL|EQUIPO_VIAL|WARNING)' } | Select-Object -Unique
        }
    }
} finally {
    $env:APPDATA = $perfilOriginal
}
