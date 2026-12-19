param([switch]$Grafica)
. "$PSScriptRoot\Comun.ps1"
foreach ($f in 'project.godot','scenes/diagnostics/diagnostico.tscn','addons/godot_mcp/plugin.cfg',
        'tests/controles.gd','tests/revisar_scripts.gd','tests/medicion.gd','core/persistence/captura.gd') {
    if (!(Test-Path -LiteralPath (Join-Path $Raiz $f) -PathType Leaf)) { throw "Falta $f" }
}
foreach ($f in Get-ChildItem -Path "$PSScriptRoot\*.ps1") {
    $errores = $null
    [void][Management.Automation.Language.Parser]::ParseFile($f.FullName,[ref]$null,[ref]$errores)
    if ($errores) { throw "Sintaxis $f. $errores" }
}
[void](Ejecutar-Godot -Opciones @('--headless','--import') -SinPuente -Limite 180)
Write-Host 'Importacion OK'
if (!(Test-Path -LiteralPath (Join-Path $Raiz '.godot'))) { throw 'Falta cache de importacion' }
$scripts = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/revisar_scripts.gd')
if ($scripts -notmatch 'SCRIPTS [1-9][0-9]* FALLOS 0') { throw "Fallo en GDScript $scripts" }
Write-Host $Matches[0]
$texto = Ejecutar-Godot -Opciones @('--headless','--quit-after','5','res://scenes/diagnostics/diagnostico.tscn')
if ($texto -notmatch 'UNSCRIPTED_DIAGNOSTICO_OK') { throw 'Fallo el diagnostico' }
foreach($escena in '', 'res://scenes/laboratories/EnvironmentLab.tscn') {
    $inicio=@('--headless','--quit-after','5')
    if($escena){$inicio += $escena}
    $texto=Ejecutar-Godot -Opciones $inicio
    if($texto -notmatch 'UNSCRIPTED_RURAL_OK'){throw "Entrada rural incorrecta $escena"}
}
$lista = @('--script','res://tests/controles.gd')
if (!$Grafica) { $lista += '--headless' }
$texto = Ejecutar-Godot -Opciones $lista -Limite 45
if ($texto -notmatch 'CONTROLES_OK') { throw 'Fallo en controles' }
if ($Grafica) {
    if ($texto -notmatch 'CAPTURA_OK res://(captures/diagnostics/[\w.-]+\.png)') { throw 'Fallo F5' }
    $png = Join-Path $Raiz $Matches[1]
    Verificar-Imagen $png 1280 720
    Write-Host $png
}
$lista=@('--script','res://tests/rural.gd')
if(!$Grafica){$lista+='--headless'}
$texto=Ejecutar-Godot -Opciones $lista -Limite 150
if($texto -notmatch 'RURAL_TEST_OK'){throw "Prueba rural incompleta $texto"}
if($Grafica){
    if($texto -notmatch 'CAPTURA_OK res://(captures/sprint_01/final/[\w.-]+\.png)'){throw 'Fallo F5 rural'}
    Verificar-Imagen (Join-Path $Raiz $Matches[1]) 720 720
    $efectos=Ejecutar-Godot -Opciones @('--script','res://tests/efectos.gd')
    if($efectos -notmatch 'VIENTO true'){throw "Fallo al aislar efectos $efectos"}
    Write-Host ($efectos -split '\r?\n' | Where-Object { $_ -match '^FRENO|^VIENTO' })
}
Write-Host 'RURAL_TEST_OK'
Write-Host 'VALIDACION_OK'
