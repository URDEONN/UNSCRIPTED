param(
    [ValidateSet('Mundo','Parcela','Demos','Plano','Interaccion','Validar')]
    [string]$Modo = 'Mundo',
    [string]$Plano = ''
)
. "$PSScriptRoot\Comun.ps1"

switch ($Modo) {
    'Mundo' {
        Write-Host 'Abriendo Builder V2 (02E.1-C) en Barrio02B real (selector de parcelas y confirmacion)...'
        Ejecutar-Godot -Opciones @('res://scenes/02e_arquitectura/ConstructorEnMundo.tscn','--','abrir-constructor') -Interactivo -SinPuente
    }
    'Parcela' {
        Write-Host 'Abriendo Builder V2 en laboratorio aislado (superficie virtual lista para construir)...'
        Ejecutar-Godot -Opciones @('res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn') -Interactivo -SinPuente
    }
    'Demos' {
        Write-Host 'Abriendo Builder V2 con las 5 viviendas de demostracion editables...'
        Ejecutar-Godot -Opciones @('res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn','--','demos') -Interactivo -SinPuente
    }
    'Plano' {
        if (-not $Plano) { throw 'Indica la ruta del plano con -Plano user://02e_arquitectura/planos/...' }
        Write-Host "Abriendo plano personalizado: $Plano"
        Ejecutar-Godot -Opciones @('res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn','--',"plano=$Plano") -Interactivo -SinPuente
    }
    'Interaccion' {
        Write-Host 'Ejecutando las 8 pruebas reales de interaccion Builder V2...'
        $out = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/02e_arquitectura/test_interaccion_v2.gd') -SinPuente -Limite 150
        if ($out -notmatch 'fallos=0') { throw "Fallo en interaccion V2`n$out" }
        Write-Host ($out -split '\r?\n' | Where-Object { $_ -match '^OK:|TEST_INTERACCION' })
        $out2 = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/02e_arquitectura/test_interaccion_v2.gd','--','verificar-mundo-proc2') -SinPuente -Limite 60
        if ($out2 -notmatch 'fallos=0') { throw "Fallo en proceso 2 V2`n$out2" }
        Write-Host ($out2 -split '\r?\n' | Select-Object -Last 2)
        Write-Host 'INTERACCION_V2_OK'
    }
    'Validar' {
        Write-Host 'Ejecutando validacion completa del Sprint 02E.1-C...'
        $tests = @(
            'res://tests/02e_arquitectura/test_c1_parcelas_paredes_suelos.gd',
            'res://tests/02e_arquitectura/test_c2_habitaciones_aberturas.gd',
            'res://tests/02e_arquitectura/test_c3_plantas_escaleras_techos.gd',
            'res://tests/02e_arquitectura/test_c4_exteriores_acabados.gd',
            'res://tests/02e_arquitectura/test_c5_planos_persistencia_integracion.gd',
            'res://tests/02e_arquitectura/test_interaccion_v2.gd'
        )
        foreach ($t in $tests) {
            Write-Host "=== $t ==="
            $out = Ejecutar-Godot -Opciones @('--headless','--script',$t) -SinPuente -Limite 150
            if ($out -notmatch 'fallos=0') { throw "Fallo en $t`n$out" }
            Write-Host ($out -split '\r?\n' | Select-Object -Last 2)
        }
        Write-Host '=== Persistencia entre procesos (C5 + V2 Mundo) ==='
        $out2 = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/02e_arquitectura/test_c5_planos_persistencia_integracion.gd','--','verificar-proceso-2') -SinPuente -Limite 60
        if ($out2 -notmatch 'fallos=0') { throw "Fallo en proceso 2 C5`n$out2" }
        $out3 = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/02e_arquitectura/test_interaccion_v2.gd','--','verificar-mundo-proc2') -SinPuente -Limite 60
        if ($out3 -notmatch 'fallos=0') { throw "Fallo en proceso 2 V2`n$out3" }
        Write-Host 'VALIDACION_02E_1_C_OK'
    }
}
