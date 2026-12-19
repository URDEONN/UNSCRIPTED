param([ValidateSet('sondeo','matriz','movil')][string]$Serie='sondeo',
    [ValidateRange(1,5)][int]$Repeticiones=1)
. "$PSScriptRoot\Comun.ps1"
$plan=@('1,2,28')
if($Serie -eq 'matriz'){$plan=@('0,2,28','1,2,28','2,2,28','1,1,28','1,3,28','2,2,56')}
$render=if($Serie -eq 'movil'){'mobile'}else{'forward_plus'}
$filas=@()
for($vuelta=0;$vuelta -lt $Repeticiones;$vuelta++){
    if($vuelta%2){[array]::Reverse($plan)}
    foreach($ensayo in $plan){
        $q,$r,$n=$ensayo.Split(',')
        $archivo=(& "$PSScriptRoot\Benchmark.ps1" -Calidad $q -Preset $r -Cantidad $n -Render $render -Estres:($n -eq '56') | Select-Object -Last 1)
        $d=Get-Content -LiteralPath $archivo -Raw -Encoding UTF8 | ConvertFrom-Json
        if($d.configuracion.calidad -ne $q -or $d.configuracion.vehiculos -ne 2*[int]$n -or $d.vsync -ne 0){throw "Inconsistencia en $archivo"}
        $filas+=[IO.Path]::GetFileName($archivo)
        Write-Host "$ensayo $($d.fps_medio) FPS, p95 $($d.ms_p95) ms, $($d.draw_calls_frame) llamadas, $archivo"
    }
}
$filas | Set-Content (Join-Path $Raiz "captures/sprint_01/benchmarks/$Serie.txt") -Encoding ASCII
