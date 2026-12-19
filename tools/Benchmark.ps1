param(
    [string]$Escena='scenes/main/rural.tscn',
    [ValidateRange(0,4)][int]$Preset=2,[ValidateRange(0,2)][int]$Calidad=1,
    [ValidateRange(0,64)][int]$Cantidad=28,[switch]$Estres,
    [ValidateRange(320,7680)][int]$Ancho=1920, [ValidateRange(180,4320)][int]$Alto=1080,
    [ValidateRange(2,3600)][int]$Calentamiento=120, [ValidateRange(30,36000)][int]$Muestras=600,
    [ValidateSet('forward_plus','mobile','gl_compatibility')][string]$Render='forward_plus',
    [ValidateRange(10,3600)][int]$Limite=120
)
. "$PSScriptRoot\Comun.ps1"
$ruta = Obtener-Escena $Escena
$grupo = if($ruta -eq 'res://scenes/main/rural.tscn'){'sprint_01/benchmarks'}else{'benchmarks'}
$destino = Nueva-Salida $grupo $ruta $Render 'json'
$lista = @('--resolution',"$($Ancho)x$Alto",'--disable-vsync','--rendering-method',$Render,
    '--script','res://tests/medicion.gd','--',"ancho=$Ancho","alto=$Alto",'modo=medir',"escena=$ruta","destino=$destino",
    "calor=$Calentamiento","muestras=$Muestras","preset=$Preset","cantidad=$Cantidad","calidad=$Calidad")
if($Estres){$lista+='estres=1'}
$texto = Ejecutar-Godot -Opciones $lista -Limite $Limite
if ($texto -notmatch 'BENCHMARK_OK') { throw "Medicion incompleta $texto" }
$d = Get-Content -LiteralPath $destino -Encoding UTF8 -Raw | ConvertFrom-Json
if ($d.serie_ms.Count -ne $Muestras -or $d.ancho -ne $Ancho -or $d.alto -ne $Alto -or $d.renderer -ne $Render) {
    throw "Los parametros reales no coinciden. Revisa $destino"
}
$d | Select-Object -Property * -ExcludeProperty serie_ms | Format-List
Write-Output $destino
