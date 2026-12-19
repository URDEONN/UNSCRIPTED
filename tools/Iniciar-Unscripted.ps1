param([ValidateRange(0,36000)][int]$Fotogramas=0, [string]$Escena='')
. "$PSScriptRoot\Comun.ps1"
$lista = @()
if ($Fotogramas) { $lista += @('--quit-after',"$Fotogramas") }
if ($Escena) { $lista += @(Obtener-Escena $Escena) }
if (!$Escena -or $Escena -match '(rural|EnvironmentLab)\.tscn$') {
    $lista += @('--borderless','--resolution','1920x1080')
}
$texto = Ejecutar-Godot -Opciones $lista -Interactivo:(!$Fotogramas)
if ($Fotogramas) { Write-Output $texto }
