param(
    [string]$Escena='scenes/diagnostics/diagnostico.tscn',
    [ValidateSet('diagnostics','environment','vfx','benchmarks','sprint_01/iterations')][string]$Grupo='diagnostics',
    [ValidateRange(0,4)][int]$Preset=2, [ValidateRange(0,3)][int]$Hora=1,
    [ValidateRange(0,2)][int]$Calidad=1,[ValidateRange(0,360)][int]$Instante=0,
    [ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Nombre='base',
    [ValidateRange(320,7680)][int]$Ancho=1280, [ValidateRange(180,4320)][int]$Alto=720,
    [ValidateRange(2,1800)][int]$Espera=60,
    [double[]]$Posicion, [double]$Giro, [ValidateRange(10,85)][double]$Angulo,
    [ValidateRange(1,179)][double]$Zoom, [ValidateRange(0,16)][double]$Luz,
    [double]$Fase, [switch]$SinUI,
    [ValidateSet('forward_plus','mobile','gl_compatibility')][string]$Render='forward_plus'
)
. "$PSScriptRoot\Comun.ps1"
$ruta = Obtener-Escena $Escena
$destino = Nueva-Salida $Grupo $ruta $Nombre 'png'
$lista = @('--resolution',"$($Ancho)x$Alto",'--rendering-method',$Render,'--script','res://tests/medicion.gd',
    '--',"ancho=$Ancho","alto=$Alto",'modo=foto',"escena=$ruta","destino=$destino","calor=$Espera")
if ($SinUI) { $lista += 'sin_ui=1' }
$lista += @("preset=$Preset","hora=$Hora","calidad=$Calidad","instante=$Instante")
if ($PSBoundParameters.ContainsKey('Posicion')) {
    if ($Posicion.Count -ne 3) { throw 'Posicion requiere X,Y,Z' }
    $lista += 'pos=' + (($Posicion | ForEach-Object { $_.ToString([Globalization.CultureInfo]::InvariantCulture) }) -join ',')
}
foreach ($clave in 'Giro','Angulo','Zoom','Luz','Fase') {
    if ($PSBoundParameters.ContainsKey($clave)) {
        if ($clave -eq 'Fase' -and $ruta -ne 'res://scenes/diagnostics/diagnostico.tscn') { throw 'Fase solo se admite en diagnostico' }
        $lista += $clave.ToLowerInvariant() + '=' + $PSBoundParameters[$clave].ToString([Globalization.CultureInfo]::InvariantCulture)
    }
}
$texto = Ejecutar-Godot -Opciones $lista
if ($texto -notmatch 'CAPTURA_OK') { throw "Captura incompleta $texto" }
Verificar-Imagen $destino $Ancho $Alto
Write-Output $destino
