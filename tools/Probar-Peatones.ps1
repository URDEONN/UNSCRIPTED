param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('Laboratorio','Barrio','Validar','Benchmark','Capturas')]
    [string]$Modo
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Comun.ps1')

$EscenaLab = 'res://scenes/laboratories/peatones/PeatonesLab.tscn'
$ScriptSuite = 'res://tests/peatones/suite_peatones.gd'
$ScriptBench = 'res://tests/peatones/benchmark_peatones.gd'

switch ($Modo) {
    'Laboratorio' {
        Write-Host 'Abriendo Laboratorio Peatonal (escenario de laboratorio)...'
        Ejecutar-Godot -Opciones @($EscenaLab, '--', '--modo-lab') -Interactivo -SinPuente
    }
    'Barrio' {
        Write-Host 'Abriendo Laboratorio Peatonal sobre Barrio 02E.4...'
        Ejecutar-Godot -Opciones @($EscenaLab, '--', '--modo-barrio') -Interactivo -SinPuente
    }
    'Validar' {
        Write-Host 'Ejecutando suite funcional P01..P20 en modo headless...'
        $salida = Ejecutar-Godot -Opciones @('--headless', '--script', $ScriptSuite) -Limite 120 -SinPuente
        Write-Host $salida
    }
    'Benchmark' {
        Write-Host 'Ejecutando benchmark de rendimiento peatonal (25..500 agentes)...'
        $salida = Ejecutar-Godot -Opciones @('--headless', '--script', $ScriptBench) -Limite 120 -SinPuente
        Write-Host $salida
    }
    'Capturas' {
        Write-Host 'Generando capturas graficas reales del Laboratorio Peatonal...'
        $outPan = Nueva-Salida -Grupo 'sprint_03a_peatones' -Escena $EscenaLab -Nombre 'barrio_panoramica' -Extension 'png'
        $outCruce = Nueva-Salida -Grupo 'sprint_03a_peatones' -Escena $EscenaLab -Nombre 'barrio_cruce' -Extension 'png'
        $outLab = Nueva-Salida -Grupo 'sprint_03a_peatones' -Escena $EscenaLab -Nombre 'escenario_lab' -Extension 'png'

        [void](Ejecutar-Godot -Opciones @('--windowed', '--resolution', '1280x720', $EscenaLab, '--', '--modo-barrio', '--vista=panoramica', "--captura-salida=$outPan") -Limite 90 -SinPuente)
        Verificar-Imagen -Archivo $outPan -Ancho 1280 -Alto 720
        Write-Host "Captura 1 OK: $outPan"

        [void](Ejecutar-Godot -Opciones @('--windowed', '--resolution', '1280x720', $EscenaLab, '--', '--modo-barrio', '--vista=cruce', "--captura-salida=$outCruce") -Limite 90 -SinPuente)
        Verificar-Imagen -Archivo $outCruce -Ancho 1280 -Alto 720
        Write-Host "Captura 2 OK: $outCruce"

        [void](Ejecutar-Godot -Opciones @('--windowed', '--resolution', '1280x720', $EscenaLab, '--', '--modo-lab', "--captura-salida=$outLab") -Limite 90 -SinPuente)
        Verificar-Imagen -Archivo $outLab -Ancho 1280 -Alto 720
        Write-Host "Captura 3 OK: $outLab"
    }
}
