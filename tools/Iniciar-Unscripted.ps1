param([ValidateRange(0,36000)][int]$Fotogramas=0, [string]$Escena='')
. "$PSScriptRoot\Comun.ps1"
$lista = @()
if ($Fotogramas) { $lista += @('--quit-after',"$Fotogramas") }
if ($Escena) { $lista += @(Obtener-Escena $Escena) }
$texto = Ejecutar-Godot -Opciones $lista -Interactivo:(!$Fotogramas)
if ($Fotogramas) { Write-Output $texto }
