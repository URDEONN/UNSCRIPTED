#requires -Version 5.1
param([ValidateRange(-1,12)][int]$Opcion = -1, [switch]$Regenerar)
. "$PSScriptRoot/Comun.ps1"

function Registrar-DiagnosticoArquitectura {
    $estados = @('Correcto','Fallo','Parcial','No probado')
    $informe = @("# UNSCRIPTED 02E.3 - $(Get-Date -Format s)", "Equipo: $env:COMPUTERNAME")
    foreach ($tema in @('Inicio y apertura con B','Parcela, pendientes y limites','Muros y habitaciones',
        'Huecos, puertas y ventanas','Materiales y suelos','Piso 2 y escaleras','Techos y patios',
        'Exteriores y jardin','Cercos y portones','Seleccion, rotacion y movimiento',
        'Deshacer, rehacer y Esc','UI y miniaturas','Confirmar y reeditar','Demoler',
        'F, conduccion y colisiones','Guardar y volver a cargar','Barrio','Noche y faros',
        'Vias y trafico','Rendimiento')) {
        do {
            $r = Read-Host "$tema [1 Correcto / 2 Fallo / 3 Parcial / 4 No probado]"
        } until ($r -match '^[1-4]$')
        $nota = Read-Host 'Observaciones (Enter para omitir)'
        $informe += "- $tema - $($estados[[int]$r-1]) $nota"
    }
    $ruta = Join-Path $Local ("diagnostico-02e3-" + [guid]::NewGuid().ToString('N') + '.md')
    $informe | Set-Content -LiteralPath $ruta -Encoding UTF8
    $informe
    Write-Host "Informe en $ruta"
}

function Probar-Arquitectura([int]$Numero) {
    $escenas = 'res://scenes/02e_arquitectura'
    $pruebas = 'res://tests/02e_arquitectura'
    # El worktree nuevo no incluye los recursos importados ni la lista de clases.
    if ($Numero -ge 1 -and $Numero -le 9 -and
        !(Test-Path -LiteralPath (Join-Path $Raiz '.godot/global_script_class_cache.cfg'))) {
        Write-Host 'Primera ejecucion. Importando recursos del proyecto...'
        [void](Ejecutar-Godot -Opciones @('--headless','--import') -SinPuente -Limite 600)
    }
    switch ($Numero) {
        1 { Ejecutar-Godot -Opciones @() -Interactivo }
        2 { Ejecutar-Godot -Opciones @("$escenas/Barrio02E3.tscn") -Interactivo }
        3 { Ejecutar-Godot -Opciones @("$escenas/LaboratorioArquitectura.tscn") -Interactivo }
        4 { Ejecutar-Godot -Opciones @("$escenas/Catalogo02E3.tscn",'--','Exteriores') -Interactivo }
        5 { Ejecutar-Godot -Opciones @("$escenas/Catalogo02E3.tscn",'--','Techos') -Interactivo }
        6 { Ejecutar-Godot -Opciones @("$escenas/Barrio02E3.tscn",'--','Conducir') -Interactivo }
        7 { Ejecutar-Godot -Opciones @("$escenas/Barrio02E3.tscn",'--','Noche') -Interactivo }
        8 {
            $lista = Get-ChildItem -Path (Join-Path $Raiz 'tests/02e_arquitectura') -Filter 'test*.gd'
            foreach ($test in @($lista.Name) + 'medir_02e3.gd') {
                Write-Host $test
                Ejecutar-Godot -Opciones @('--headless','-s',"$pruebas/$test") -Limite 600
            }
        }
        9 {
            Ejecutar-Godot -Opciones @('--headless','-s',"$pruebas/medir_02e3.gd",'--','bench') -Limite 600
            Ejecutar-Godot -Opciones @("--resolution","1280x720","--disable-vsync","-s","$pruebas/render_02e3.gd") -Limite 1200
        }
        10 {
            $pagina = Join-Path $Raiz 'captures/02e3_arquitectura/galeria.html'
            if ($Regenerar -or !(Test-Path -LiteralPath $pagina)) {
                $motor = Buscar-Godot
                $generador = Join-Path $PSScriptRoot 'galeria_02e3.py'
                if (Get-Command py -ErrorAction SilentlyContinue) { & py -3 $generador --godot $motor }
                else { & python $generador --godot $motor }
                if ($LASTEXITCODE -ne 0) { throw 'Fallo en la generacion de la galeria' }
            }
            Start-Process -FilePath $pagina
        }
        11 { Registrar-DiagnosticoArquitectura }
        12 {
            & "$PSScriptRoot/Validar-Proyecto.ps1" -Grafica
            Probar-Arquitectura 8
        }
    }
}

if ($Opcion -ge 0) { Probar-Arquitectura $Opcion; return }
while ($true) {
    Write-Host @'
UNSCRIPTED | 02E.3
 1 Juego normal                           7 Barrio nocturno
 2 Barrio demostrativo                    8 Pruebas automaticas
 3 Laboratorio arquitectonico             9 Benchmark
 4 Exteriores (flechas)                  10 Galeria offline
 5 Techos (flechas)                      11 Diagnostico manual
 6 Colisiones al volante                 12 Validacion completa
 0 Salir
'@
    $numero = Read-Host 'Opcion'
    if ($numero -eq '0' -or $null -eq $numero) { break }
    if ($numero -match '^([1-9]|1[0-2])$') {
        try { Probar-Arquitectura ([int]$numero) }
        catch { Write-Warning $_.Exception.Message }
    }
}
