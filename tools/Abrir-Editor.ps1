param([ValidateRange(0,36000)][int]$Fotogramas=0)
. "$PSScriptRoot\Comun.ps1"
$lista = @('--editor')
if ($Fotogramas) { $lista += @('--quit-after',"$Fotogramas") }
$texto = Ejecutar-Godot -Opciones $lista -Interactivo:(!$Fotogramas)
if ($Fotogramas) { Write-Output $texto }
