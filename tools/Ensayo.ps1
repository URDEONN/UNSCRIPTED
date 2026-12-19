param([ValidatePattern('^[a-z0-9_-]+$')][string]$Serie='base',
    [ValidateRange(0,4)][int]$Preset=2, [ValidateRange(0,3)][int]$Hora=1,
    [ValidateRange(10,85)][int]$Angulo=50, [ValidateRange(5,94)][int]$Zoom=54,
    [ValidatePattern('^[-0-9.,]+$')][string]$Pos='0,0,0',
    [ValidateRange(-360,360)][int]$Giro=0, [switch]$Vivero)
. "$PSScriptRoot\Comun.ps1"
$dir = Join-Path $Raiz 'captures/sprint_01/iterations'
[void][IO.Directory]::CreateDirectory($dir)
$destino=Join-Path $dir "$Serie.png"
$size=@('480x270','640x360','960x540','1920x1080','720x720')[$Preset] -split 'x'
$lista=@('--script','res://tests/medicion.gd','--',"ancho=$($size[0])","alto=$($size[1])",
    'modo=foto','escena=res://scenes/main/rural.tscn',"destino=$destino",'calor=8','sin_ui=1',
    "angulo=$Angulo","zoom=$Zoom","pos=$Pos","giro=$Giro","preset=$Preset","hora=$Hora")
if($Vivero){$lista+='vivero=1'}
Ejecutar-Godot -Opciones $lista -Limite 40
Verificar-Imagen $destino $size[0] $size[1]
