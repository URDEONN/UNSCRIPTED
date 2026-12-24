param([ValidateRange(0,36000)][int]$Fotogramas=0, [string]$Escena='')
. "$PSScriptRoot\Comun.ps1"
if (!(Test-Path -Path "$Raiz\.godot\imported\InterVariable.ttf-*.fontdata")) {
    Ejecutar-Godot -Opciones @('--headless','--import') -SinPuente -Limite 180 | Out-Null
}
$lista = @()
if ($Fotogramas) { $lista += @('--quit-after',"$Fotogramas") }
if ($Escena) { $lista += @(Obtener-Escena $Escena) }
if (!$Fotogramas) {
    $lista += @('--fullscreen')
}
$texto = Ejecutar-Godot -Opciones $lista -Interactivo:(!$Fotogramas)
if ($Fotogramas) { Write-Output $texto }
