param(
    [ValidateSet('Validar','Barrio','ReproducirTaco','PartidaA','PartidaB','Recuperacion',
        'Trafico','Unidireccionales','Geometria','Persistencia','Estres','Resistencia','Galeria','Pruebas','Perfil','Ruta')]
    [string]$Modo='Pruebas',
    [string]$Partida='',
    [ValidateRange(1,86400)][int]$Segundos=120,
    [ValidateRange(1,2147483647)][int]$Semilla=37127,
    [ValidateRange(2,1000)][int]$Vehiculos=56,
    [ValidateRange(10,120)][int]$Kmh=95,
    [ValidateRange(0,36000)][int]$Fotogramas=0,
    [switch]$Fotos
)
. "$PSScriptRoot\Comun.ps1"
$Carpeta = Join-Path $Local ('sprint_02b1\'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($Carpeta)
$DuracionExplicita = $PSBoundParameters.ContainsKey('Segundos')
$FlotaExplicita = $PSBoundParameters.ContainsKey('Vehiculos')
if ($Vehiculos%2) { throw 'Usa una flota par para repartirla entre ambos sentidos.' }
Write-Host "Resultados $Carpeta"

function Invoke-EnsayoVial([string]$Nombre,[string]$Marca,[string[]]$Datos=@(),[switch]$Ventana) {
    $opciones = @('--headless')
    if ($Ventana) { $opciones = @('--disable-vsync','--resolution','1920x1080') }
    $opciones += @('--script',"res://tests/$Nombre.gd")
    if ($Datos.Count) { $opciones += @('--')+$Datos }
    $registro = Join-Path $Carpeta ("$Nombre-"+[guid]::NewGuid().ToString('N')+'.log')
    try {
        $texto = Ejecutar-Godot -Opciones $opciones -SinPuente -Limite ([Math]::Max(900,$Segundos*2))
        $texto | Set-Content -LiteralPath $registro -Encoding UTF8
        if (!$texto.Contains($Marca)) { throw "No se obtuvo $Marca. Consulta $registro" }
        $texto -split '\r?\n' | Where-Object { $_ -match '^(T |ID |PROGRESO|RESUMEN|TRAFICO|MEDIDA|CARGA|GUARDAR|LEER|RUTA|.*_OK)' } | Select-Object -Unique
    } catch {
        $_ | Out-String | Add-Content -LiteralPath $registro -Encoding UTF8
        throw
    }
}

function Test-Continuidad([string]$Archivo) {
    $serie = [guid]::NewGuid().ToString('N')
    foreach ($fase in 'escribir','leer') {
        Invoke-EnsayoVial continuidad_02b1 CONTINUIDAD_02B1_OK @($fase,$serie,$Archivo)
    }
}

function Test-Atasco([string]$Caso) {
    $original = $Partida
    if (!$original) {
        $ruta = Join-Path $env:APPDATA 'Godot\app_userdata\UNSCRIPTED\saves'
        $busqueda = Ejecutar-Godot -Opciones @('--headless','--script','res://tests/buscar_02b1.gd','--',$ruta,$Caso) -SinPuente
        if ($busqueda -notmatch '(?m)^CASO ([^\r\n]+)') { throw "Falta la partida $Caso. Usa -Partida con un archivo .uns" }
        $original = Join-Path $ruta $Matches[1]
    }
    $f = Get-Item -LiteralPath $original
    if ($f.Extension -ne '.uns' -or $f.Length -gt 16777216) { throw 'Archivo de prueba no admitido' }
    $huella = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
    $copia = Join-Path $Carpeta "$Caso.uns"
    Copy-Item -LiteralPath $f.FullName -Destination $copia
    if ((Get-FileHash -LiteralPath $copia).Hash -ne $huella) { throw 'Error de copia' }
    "$Caso $($f.Length) $huella" | Add-Content -Encoding ascii -LiteralPath (Join-Path $Carpeta 'origen.txt')
    try {
        $archivo = $copia.Replace('\','/')
        Invoke-EnsayoVial taco_02b1 RECUPERACION_OK @($archivo,"$Segundos",$Caso)
        if ($Modo -eq 'Recuperacion') { Test-Continuidad $archivo }
        if ($Fotos) { Invoke-EnsayoVial fotos_taco FOTOS_OK @($archivo,$Caso) -Ventana }
    } finally {
        if ((Get-FileHash -LiteralPath $f.FullName).Hash -ne $huella) { throw "El original $Caso cambio durante la prueba" }
    }
}

if ($Modo -eq 'Ruta') { & "$PSScriptRoot\Sprint-02B.ps1" Ruta }
if ($Modo -eq 'Perfil') { Invoke-EnsayoVial perfil_02b PERFIL_02B_OK -Ventana }
if ($Modo -eq 'Barrio') {
    $opciones = @('--borderless','--resolution','1920x1080','res://scenes/main/Barrio02B1.tscn')
    if ($Fotogramas) { $opciones += @('--quit-after',"$Fotogramas") }
    Ejecutar-Godot -Opciones $opciones -SinPuente -Interactivo:(!$Fotogramas)
}
if ($Modo -in 'PartidaA','PartidaB','Recuperacion','ReproducirTaco') {
    if ($Modo -eq 'PartidaA') { Test-Atasco A }
    elseif ($Modo -eq 'PartidaB') { Test-Atasco B }
    elseif ($Partida) { Test-Atasco Archivo }
    else { Test-Atasco A; Test-Atasco B }
}
if ($Modo -in 'Trafico','Pruebas','Validar') {
    Invoke-EnsayoVial seguimiento_02b1 SEGUIMIENTO_02B1_OK
    Invoke-EnsayoVial red_02b RED_02B_OK
    Invoke-EnsayoVial seguridad_02b PRUEBA_SEGURIDAD_OK
    Invoke-EnsayoVial carga_02b1 CARGA_02B1_OK @('barrio',"$Segundos","$Vehiculos","$Kmh","$Semilla")
}
if ($Modo -in 'Unidireccionales','Pruebas','Validar') { Invoke-EnsayoVial direccion_02b1 DIRECCION_02B1_OK }
if ($Modo -in 'Persistencia','Pruebas','Validar') {
    & "$PSScriptRoot\Sprint-02B.ps1" Partidas
    Invoke-EnsayoVial gestion_02b1 GESTION_02B1_OK
    Test-Continuidad barrio
}
if ($Modo -eq 'Estres') {
    $flotas = @(56,100,250,500,1000)
    if ($FlotaExplicita) { $flotas = @($Vehiculos) }
    if (!$DuracionExplicita) { $Segundos=20 }
    foreach ($n in $flotas) { Invoke-EnsayoVial carga_02b1 CARGA_02B1_OK @('estres',"$Segundos","$n","$Kmh","$Semilla") }
}
if ($Modo -eq 'Resistencia') {
    if (!$DuracionExplicita) { $Segundos=5400 }
    if (!$PSBoundParameters.ContainsKey('Semilla')) { $Semilla=37129 }
    Invoke-EnsayoVial carga_02b1 CARGA_02B1_OK @('sintetico',"$Segundos","$Vehiculos","$Kmh","$Semilla")
}
if ($Modo -in 'Geometria','Galeria','Validar') { Invoke-EnsayoVial arte_02b1 ARTE_02B1_OK -Ventana }
if ($Modo -in 'Galeria','Validar') {
    Invoke-EnsayoVial galeria_02b GALERIA_02B_OK -Ventana
    Invoke-EnsayoVial gestion_02b1 GESTION_02B1_OK -Ventana
}
if ($Modo -eq 'Validar') { & "$PSScriptRoot\Validar-Proyecto.ps1" -Grafica }
Write-Host "SPRINT_02B1_OK $Modo"
