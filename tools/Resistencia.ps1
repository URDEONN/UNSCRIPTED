. "$PSScriptRoot\Comun.ps1"
[void][IO.Directory]::CreateDirectory((Join-Path $Raiz 'captures/sprint_01/benchmarks'))
Ejecutar-Godot -Opciones @('--resolution','1920x1080','--borderless','--max-fps','60','--script','res://tests/resistencia.gd') -Limite 390
