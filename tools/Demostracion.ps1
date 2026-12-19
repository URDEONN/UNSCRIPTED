. "$PSScriptRoot\Comun.ps1"
$python=Join-Path $Local 'analisis/Scripts/python.exe'
if(!(Test-Path -LiteralPath $python)){throw 'Falta el entorno local de analisis'}
foreach($modo in 'cuadrado','principal'){
    $ruta=Join-Path $Local ([guid]::NewGuid().ToString('N')+'.rgba')
    try {
        $salida=Ejecutar-Godot -Opciones @('--disable-vsync','--script','res://tests/demostracion.gd','--',$ruta,$modo) -Limite 300
        if($salida -notmatch 'VIDEO_OK'){throw 'Grabacion interrumpida'}
        & $python "$PSScriptRoot/reference_analysis/codificar.py" $ruta $modo
        if($LASTEXITCODE){throw 'Fallo en el video'}
    } finally {
        if(Test-Path -LiteralPath $ruta){Remove-Item -LiteralPath $ruta}
    }
}
