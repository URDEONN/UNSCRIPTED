param(
    [ValidateSet('Red','Seguridad','Partidas','Pruebas','Perfil','Barrio','Galeria','Estres','Validar','VSync','Ruta')]
    [string]$Modo='Pruebas',
    [ValidateRange(0,36000)][int]$Fotogramas=0
)
. "$PSScriptRoot\Comun.ps1"
$dir = Join-Path $Local 'sprint_02b'
[void][IO.Directory]::CreateDirectory($dir)
function Invoke-Ensayo02B([string]$Prueba,[string]$Marca,[string[]]$Argumentos=@(),[switch]$Ventana) {
    $opciones = @('--headless')
    if ($Ventana) {
        $opciones = @('--resolution','1920x1080')
        if ($Modo -ne 'VSync') { $opciones += '--disable-vsync' }
    }
    $opciones += @('--script',"res://tests/$Prueba.gd")
    if ($Argumentos.Count) { $opciones += @('--') + $Argumentos }
    $texto = Ejecutar-Godot -Opciones $opciones -SinPuente -Limite 240
    $texto | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $dir "$Modo-$Prueba-$($Argumentos -join '-').log")
    if (!$texto.Contains($Marca)) { throw "Fallo en $Prueba $texto" }
    $texto -split '\r?\n' | Where-Object { $_ -match '^(MEDIDA|CALLES|PERFIL|RED|ESTRES|MUNDO|PRUEBA|RUTA|TRAFICO|PENDIENTE|GALERIA)' } | Select-Object -Unique
}
if ($Modo -eq 'Barrio') {
    $inicio = @('--borderless','--resolution','1920x1080','res://scenes/main/Barrio02B.tscn')
    if ($Fotogramas) { $inicio += @('--quit-after',"$Fotogramas") }
    Ejecutar-Godot -Opciones $inicio -Interactivo:(!$Fotogramas)
}
if ($Modo -in 'Pruebas','Validar','Red') {
    Invoke-Ensayo02B red_02b RED_02B_OK
    Invoke-Ensayo02B seguridad_02b PRUEBA_SEGURIDAD_OK
}
if ($Modo -in 'Pruebas','Validar','Partidas') {
    $id = [guid]::NewGuid().ToString('N')
    foreach ($fase in 'escribir','leer') { Invoke-Ensayo02B partidas MUNDO_OK @($fase,$id) }
}
if ($Modo -eq 'Seguridad') { Invoke-Ensayo02B seguridad_02b PRUEBA_SEGURIDAD_OK }
if ($Modo -eq 'Ruta') { Invoke-Ensayo02B partidas RUTA @('ruta') }
if ($Modo -in 'Perfil','VSync') { Invoke-Ensayo02B perfil_02b PERFIL_02B_OK @($Modo) -Ventana }
if ($Modo -eq 'Estres') { Invoke-Ensayo02B estres_02b ESTRES_OK }
if ($Modo -in 'Galeria','Validar') { Invoke-Ensayo02B galeria_02b GALERIA_02B_OK -Ventana }
if ($Modo -eq 'Validar') { & "$PSScriptRoot\Urbano.ps1" Validar }
