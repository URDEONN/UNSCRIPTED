param(
    [Parameter(Position=0)]
    [ValidateSet('Laboratorio','Pilotos','Dormitorio','Living','Cocina','Bano','Comedor','Validar','Benchmark','Capturas','Galeria')]
    [string]$Modo = 'Laboratorio'
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Comun.ps1"

$escenaLab = 'res://scenes/laboratories/mobiliario_v1/MobiliarioLab.tscn'
$dirDemos = 'res://scenes/laboratories/mobiliario_v1'
$capturas = 'captures/03e_mobiliario'

function Filtrar([string]$Texto, [string]$Patron) {
    $Texto -split '\r?\n' | Where-Object { $_ -match $Patron } | Select-Object -Unique
}

switch ($Modo) {
    'Validar' {
        & "$PSScriptRoot\Validar-Proyecto.ps1"
        foreach ($prueba in 'mobiliario_v1/check', 'mobiliario_v1/benchmark') {
            Write-Host "== $prueba =="
            $salida = Ejecutar-Godot -Opciones @('--headless','--script',"res://tests/$prueba.gd") -SinPuente -Limite 600
            Filtrar $salida 'CHECK_OK|CHECK_FALLOS|BENCH|CATALOGO|FALLO|SCRIPT ERROR'
        }
        return
    }
    'Benchmark' {
        $salida = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/mobiliario_v1/benchmark.gd') -SinPuente -Limite 600
        Filtrar $salida 'BENCH|CATALOGO|FALLO|SCRIPT ERROR'
        return
    }
    'Pilotos' {
        # Seis modelos piloto: 6 vistas + escala con humano (modo gráfico).
        $salida = Ejecutar-Godot -Opciones @('--script','res://tests/mobiliario_v1/capturas.gd','--','--solo-pilotos') -Limite 600
        Filtrar $salida 'CAPTURA|CAPTURAS_FIN|SCRIPT ERROR'
        return
    }
    'Capturas' {
        $salida = Ejecutar-Godot -Opciones @('--script','res://tests/mobiliario_v1/capturas.gd') -Limite 900
        Filtrar $salida 'CAPTURA|CAPTURAS_FIN|SCRIPT ERROR'
        return
    }
    'Galeria' {
        # Genera galeria HTML offline en captures/03e_mobiliario/galeria.html
        $salida = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/mobiliario_v1/galeria.gd') -SinPuente -Limite 300
        Filtrar $salida 'GALERIA|FALLO|SCRIPT ERROR'
        return
    }
    'Laboratorio' {
        [void](Ejecutar-Godot -Opciones @($escenaLab) -Interactivo -SinPuente -Limite 600)
        return
    }
    default {
        # Dormitorio/Living/Cocina/Bano/Comedor: escena demo interactiva.
        $escena = "res://scenes/laboratories/mobiliario_v1/Demo_$Modo.tscn"
        [void](Ejecutar-Godot -Opciones @($escena) -Interactivo -SinPuente -Limite 600)
        return
    }
}
