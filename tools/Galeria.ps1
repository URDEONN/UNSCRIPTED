param([ValidateSet('comparisons','final')][string]$Serie='comparisons')
. "$PSScriptRoot\Comun.ps1"
Ejecutar-Godot -Opciones @('--resolution','1920x1080','--borderless','--script','res://tests/galeria.gd','--',$Serie) -Limite 200
$python=Join-Path $Local 'analisis/Scripts/python.exe'
if(Test-Path -LiteralPath $python){& $python "$PSScriptRoot/reference_analysis/contacto.py" $Serie; if($LASTEXITCODE){exit $LASTEXITCODE}}
