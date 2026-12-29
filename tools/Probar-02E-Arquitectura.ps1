param(
    [ValidateSet('Mundo','Parcela','Demos','Plano','Validar')]
    [string]$Modo = 'Mundo',
    [string]$Plano = ''
)
. "$PSScriptRoot\Comun.ps1"

switch ($Modo) {
    'Mundo' {
        Write-Host 'Abriendo Constructor Arquitectonico 02E-C inyectado en Barrio02B real...'
        Ejecutar-Godot -Opciones @('res://scenes/02e_arquitectura/ConstructorEnMundo.tscn','--','abrir-constructor') -Interactivo -SinPuente
    }
    'Parcela' {
        Write-Host 'Abriendo Laboratorio Arquitectonico (parcela vacia editable)...'
        Ejecutar-Godot -Opciones @('res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn') -Interactivo -SinPuente
    }
    'Demos' {
        Write-Host 'Abriendo Laboratorio con las 5 viviendas de demostracion editables...'
        Ejecutar-Godot -Opciones @('res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn','--','demos') -Interactivo -SinPuente
    }
    'Plano' {
        if (-not $Plano) { throw 'Indica la ruta del plano con -Plano user://02e_arquitectura/planos/...' }
        Write-Host "Abriendo plano personalizado: $Plano"
        Ejecutar-Godot -Opciones @('res://scenes/02e_arquitectura/LaboratorioArquitectura.tscn','--',"plano=$Plano") -Interactivo -SinPuente
    }
    'Validar' {
        Write-Host 'Ejecutando validacion completa del Sprint 02E-C...'
        $tests = @(
            'res://tests/02e_arquitectura/test_c1_parcelas_paredes_suelos.gd',
            'res://tests/02e_arquitectura/test_c2_habitaciones_aberturas.gd',
            'res://tests/02e_arquitectura/test_c3_plantas_escaleras_techos.gd',
            'res://tests/02e_arquitectura/test_c4_exteriores_acabados.gd',
            'res://tests/02e_arquitectura/test_c5_planos_persistencia_integracion.gd'
        )
        foreach ($t in $tests) {
            Write-Host "=== $t ==="
            $out = Ejecutar-Godot -Opciones @('--headless','--script',$t) -SinPuente -Limite 120
            if ($out -notmatch 'fallos=0') { throw "Fallo en $t`n$out" }
            Write-Host ($out -split '\r?\n' | Select-Object -Last 2)
        }
        Write-Host '=== Persistencia entre procesos ==='
        $out2 = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/02e_arquitectura/test_c5_planos_persistencia_integracion.gd','--','verificar-proceso-2') -SinPuente -Limite 60
        if ($out2 -notmatch 'fallos=0') { throw "Fallo en proceso 2`n$out2" }
        Write-Host ($out2 -split '\r?\n' | Select-Object -Last 2)
        Write-Host 'VALIDACION_02E_C_OK'
    }
}
