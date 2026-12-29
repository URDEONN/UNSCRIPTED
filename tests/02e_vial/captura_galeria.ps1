param([ValidateRange(1,999)][int]$Pasada=1)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$raiz = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$capturas = Join-Path $raiz 'captures/02e_vial'
$destino = Join-Path $capturas 'galeria.html'
$titulos = [ordered]@{
    '01_manual' = 'Trazado manual'
    '02_predisenada' = 'Vía prediseñada'
    '03_lazo' = 'Lazo cerrado'
    '04_ese' = 'Curva en S'
    '05_cruce' = 'Cruce del Barrio'
    '06_pendiente' = 'Pendiente'
    '07_aerea' = 'Vista aérea'
    '08_miniaturas' = 'Miniaturas del catálogo'
    '09_conduccion' = 'Conducción'
    '10_noche' = 'Barrio de noche'
}
$escenarios = @{
    barrio_aerea = 'Vista aérea'
    barrio_cruce = 'Cruce'
    barrio_noche = 'Noche'
    barrio_conduccion = 'Conducción'
}
$metricas = [ordered]@{
    fps = 'FPS'
    fps_1pct_bajo = '1 % bajo'
    ms_media = 'Media (ms)'
    ms_p95 = 'P95 (ms)'
    ms_p99 = 'P99 (ms)'
    draws_media = 'Llamadas'
    primitivas_media = 'Primitivas'
    ram_estatica_motor_mib = 'RAM (MiB)'
    vram_motor_mib = 'VRAM (MiB)'
}
$jpeg = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq 'image/jpeg'

function Imagen-Embebida([string]$Ruta) {
    $imagen = [Drawing.Bitmap]::FromFile($Ruta)
    $flujo = New-Object IO.MemoryStream
    $parametros = New-Object Drawing.Imaging.EncoderParameters 1
    try {
        if ($imagen.Width -ne 1920 -or $imagen.Height -ne 1080) { throw "Resolución incorrecta en $Ruta" }
        $colores = @{}
        for ($y = 0; $y -lt $imagen.Height; $y += 40) {
            for ($x = 0; $x -lt $imagen.Width; $x += 40) {
                $colores[$imagen.GetPixel($x,$y).ToArgb()] = $true
            }
        }
        if ($colores.Count -lt 8) { throw "Captura uniforme en $Ruta" }
        $parametros.Param[0] = New-Object Drawing.Imaging.EncoderParameter ([Drawing.Imaging.Encoder]::Quality),([long]92)
        $imagen.Save($flujo,$jpeg,$parametros)
        return 'data:image/jpeg;base64,' + [Convert]::ToBase64String($flujo.ToArray())
    } finally {
        $parametros.Dispose()
        $flujo.Dispose()
        $imagen.Dispose()
    }
}

$figuras = New-Object Text.StringBuilder
$nav = New-Object Text.StringBuilder
foreach ($id in $titulos.Keys) {
    $titulo = $titulos[$id]
    [void]$nav.AppendLine("  <a href=`"#$id`">$titulo</a>")
    [void]$figuras.AppendLine("<section id=`"$id`"><h2>$titulo</h2>")
    if ($id -eq '01_manual') {
        [void]$figuras.AppendLine('<p>El editor de 948da87 aplicaba franja verde a la calle manual. La vía prediseñada usaba la sección predeterminada.</p>')
    }
    [void]$figuras.AppendLine('<div class="par">')
    foreach ($revision in 'antes','despues') {
        $etiqueta = if ($revision -eq 'antes') { 'Antes' } else { 'Después' }
        $src = Imagen-Embebida (Join-Path $capturas "$revision/$id.png")
        [void]$figuras.AppendLine("<figure><figcaption>$etiqueta</figcaption><button type=`"button`" aria-label=`"Ampliar $titulo ($etiqueta)`"><img src=`"$src`" alt=`"$titulo ($etiqueta)`" width=`"1920`" height=`"1080`" loading=`"lazy`"></button></figure>")
    }
    [void]$figuras.AppendLine('</div></section>')
}

$antes = Get-Content -LiteralPath (Join-Path $capturas "benchmark_antes_$Pasada.json") -Raw | ConvertFrom-Json
$despues = Get-Content -LiteralPath (Join-Path $capturas "benchmark_despues_$Pasada.json") -Raw | ConvertFrom-Json
foreach ($clave in 'api','calentamiento','calidad','godot','gpu','interna','limite_fps','muestras_por_caso','renderer','salida','semilla','sombras','vsync') {
    if (Compare-Object -ReferenceObject @($antes.$clave) -DifferenceObject @($despues.$clave)) {
        throw "El benchmark cambió de configuración en $clave"
    }
}
$filas = New-Object Text.StringBuilder
foreach ($informe in $antes,$despues) {
    if ($informe.casos.Count -ne $escenarios.Count) { throw "Casos incompletos en $($informe.revision)" }
    $etiqueta = if ($informe.revision -eq 'antes') { 'Antes' } else { 'Después' }
    foreach ($caso in $informe.casos) {
        if (!$escenarios.ContainsKey($caso.caso) -or $caso.frames_ms.Count -ne $informe.muestras_por_caso) {
            throw "Muestra inválida en $($caso.caso)"
        }
        [void]$filas.Append("<tr><th scope=`"row`">$($escenarios[$caso.caso])</th><td>$etiqueta</td>")
        foreach ($metrica in $metricas.Keys) {
            $n = [double]$caso.$metrica
            if ($n -le 0) { throw "Medición inválida en $($caso.caso) / $metrica" }
            $formato = if ($metrica -in 'draws_media','primitivas_media') { 'N0' } else { 'N2' }
            [void]$filas.Append("<td>$($n.ToString($formato,[Globalization.CultureInfo]::GetCultureInfo('es-CL')))</td>")
        }
        [void]$filas.AppendLine('</tr>')
    }
}
$cabeceras = ($metricas.Values | ForEach-Object { "<th scope=`"col`">$_</th>" }) -join ''

$html = @"
<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>UNSCRIPTED · Ingeniería vial 02E-A</title>
<style>
:root { color-scheme: dark; font-family: system-ui, sans-serif; background: #131716; color: #ebece7; }
* { box-sizing: border-box; }
body { max-width: 1500px; padding: 1.5rem clamp(1rem, 3vw, 3rem) 4rem; margin: auto; }
header, section { border-bottom: 1px solid #48514b; padding: 1.5rem 0; }
h1 { font-size: clamp(1.7rem, 4vw, 2.8rem); margin: 0; }
h2 { margin-top: 0; }
p { max-width: 80ch; color: #bdc7bf; line-height: 1.5; }
nav { display: flex; flex-wrap: wrap; gap: .5rem 1rem; margin-top: 1rem; }
a { color: #aee5b5; text-underline-offset: .2em; }
.par { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 1rem; }
figure { margin: 0; }
figcaption { padding-bottom: .5rem; font-weight: 600; }
button { color: inherit; cursor: pointer; }
figure button { display: block; width: 100%; padding: 0; border: 1px solid #48514b; background: #191f1b; cursor: zoom-in; }
img { display: block; width: 100%; height: auto; }
.tabla { overflow-x: auto; }
table { border-collapse: collapse; width: 100%; white-space: nowrap; font-variant-numeric: tabular-nums; }
th, td { border-bottom: 1px solid #48514b; padding: .6rem; text-align: right; }
th:first-child { text-align: left; }
dialog { max-width: 96vw; max-height: 96vh; border: 1px solid #748078; padding: .75rem; background: #131716; }
dialog form { display: flex; justify-content: flex-end; margin-bottom: .5rem; }
dialog img { max-width: min(1920px, 91vw); max-height: 85vh; width: auto; object-fit: contain; }
dialog::backdrop { background: #000b; }
@media (max-width: 700px) { .par { grid-template-columns: 1fr; } }
</style>
</head>
<body>
<header>
<h1>UNSCRIPTED · Ingeniería vial 02E-A</h1>
<p>Capturas de Godot 4.8 en Forward+ a 1920 × 1080. La columna «Antes» corresponde a la revisión 948da87. Selecciona una imagen para ampliarla.</p>
<nav aria-label="Casos">
$nav
<a href="#rendimiento">Rendimiento</a>
</nav>
</header>
<main>
$figuras
<section id="rendimiento">
<h2>Rendimiento del Barrio</h2>
<p>Una pasada por revisión en $($antes.gpu), Vulkan $($antes.api), resolución interna y salida de 1920 × 1080, calidad alta y VSync desactivada. Cada caso descarta $($antes.calentamiento) cuadros y mide $($antes.muestras_por_caso).</p>
<div class="tabla"><table>
<thead><tr><th scope="col">Caso</th><th scope="col">Revisión</th>$cabeceras</tr></thead>
<tbody>$filas</tbody></table></div>
<p>El 1 % bajo usa la duración media de los cuatro cuadros más lentos. El tráfico avanza en tiempo real y puede recorrer distancias distintas entre pasadas. Las cifras abarcan el escenario completo. RAM y VRAM son monitores del motor.</p>
</section>
</main>
<dialog aria-label="Vista ampliada"><form method="dialog"><button type="submit">Cerrar</button></form><img alt=""></dialog>
<script>
const ampliada = document.querySelector("dialog");
const imagen = ampliada.querySelector("img");
document.querySelectorAll("figure button").forEach(boton => {
  boton.addEventListener("click", () => {
    const origen = boton.querySelector("img");
    imagen.src = origen.src;
    imagen.alt = origen.alt;
    ampliada.showModal();
  });
});
</script>
</body>
</html>
"@
[IO.File]::WriteAllText($destino,$html,[Text.UTF8Encoding]::new($false))
Write-Host "Galería generada con $($titulos.Count * 2) imágenes embebidas. $destino"
