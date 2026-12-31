param(
    [Parameter(Position=0)]
    [ValidateSet('Laboratorio','Barrio','Validar','Benchmark','Capturas')]
    [string]$Modo = 'Laboratorio'
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Comun.ps1"

$escenaLab = 'res://scenes/laboratories/humanos_v1/HumanosV1Lab.tscn'
$escenaHumano = 'res://rendering/humanos_v1/humano_v1.tscn'

switch ($Modo) {
    'Validar' {
        & "$PSScriptRoot\Validar-Proyecto.ps1"
        foreach ($prueba in 'humanos_v1/check', 'humanos_v1/check_glb', 'humanos_v1/barrio', 'humanos_v1/benchmark') {
            Write-Host "== $prueba =="
            $salida = Ejecutar-Godot -Opciones @('--headless','--script',"res://tests/$prueba.gd") -SinPuente -Limite 300
            $salida -split '\r?\n' | Where-Object { $_ -match 'OK   |FALLO|FALLOS|BENCH|HUMANOS_GLB|BARRIO_03B|SCRIPT ERROR' } | Select-Object -Unique
        }
        return
    }
    'Benchmark' {
        $salida = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/humanos_v1/benchmark.gd') -SinPuente -Limite 300
        $salida -split '\r?\n' | Where-Object { $_ -match 'BENCH|FALLO|SCRIPT ERROR' } | Select-Object -Unique
        return
    }
    'Barrio' {
        # Prueba urbana read-only: paradero + banca reales + habitantes.
        $salida = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/humanos_v1/barrio.gd') -SinPuente -Limite 300
        $salida -split '\r?\n' | Where-Object { $_ -match 'OK   |FALLO|BARRIO_03B|SCRIPT ERROR' } | Select-Object -Unique
        return
    }
    'Capturas' {
        # Capturas del piloto H01, arquetipos y LODs (modo gráfico real).
        $salida = Ejecutar-Godot -Opciones @('--script','res://tests/humanos_v1/capturas.gd') -Limite 300
        $salida -split '\r?\n' | Where-Object { $_ -match 'CAPTURA|CAPTURAS_FIN|SCRIPT ERROR' } | Select-Object -Unique
        # Captura del laboratorio y del barrio urbano.
        $salida = Ejecutar-Godot -Opciones @($escenaLab,'--','--capturar','captures/03b_humanos_v1/lab') -Limite 180
        $salida -split '\r?\n' | Where-Object { $_ -match 'LAB_CAPTURA|LAB_CAPTURAS_FIN|SCRIPT ERROR' } | Select-Object -Unique
        $salida = Ejecutar-Godot -Opciones @('--script','res://tests/humanos_v1/barrio.gd','--','--capturas','captures/03b_humanos_v1/barrio') -Limite 180
        $salida -split '\r?\n' | Where-Object { $_ -match 'BARRIO_CAPTURA|BARRIO_03B|SCRIPT ERROR' } | Select-Object -Unique
        return
    }
    'Laboratorio' {
        [void](Ejecutar-Godot -Opciones @($escenaLab) -Interactivo -SinPuente -Limite 600)
        return
    }
}
