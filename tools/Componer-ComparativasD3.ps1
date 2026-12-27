$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$Raiz = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$DirD2 = Join-Path $Raiz 'captures\infraestructura\d2'
$DirD3 = Join-Path $Raiz 'captures\infraestructura\d3'
$JsonD3 = Get-Content -LiteralPath (Join-Path $DirD3 'datos_modelos.json') -Encoding UTF8 -Raw | ConvertFrom-Json

$DatosD2 = @{}
$RutaJsonD2 = Join-Path $DirD2 'datos_modelos.json'
if (Test-Path -LiteralPath $RutaJsonD2) {
    $RawD2 = Get-Content -LiteralPath $RutaJsonD2 -Encoding UTF8 -Raw | ConvertFrom-Json
    if ($RawD2 -is [System.Array]) {
        foreach ($it in $RawD2) { if ($it.id) { $DatosD2[$it.id] = $it } }
    } elseif ($RawD2.PSObject.Properties['modelos'] -and $RawD2.modelos -is [System.Array]) {
        foreach ($it in $RawD2.modelos) { if ($it.id) { $DatosD2[$it.id] = $it } }
    } else {
        foreach ($p in $RawD2.PSObject.Properties) { $DatosD2[$p.Name] = $p.Value }
    }
}

$FontTitulo = New-Object Drawing.Font('Segoe UI', 12, [Drawing.FontStyle]::Bold)
$FontSub = New-Object Drawing.Font('Segoe UI', 9, [Drawing.FontStyle]::Regular)
$BrushBg = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(24, 28, 34))
$BrushSep = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(52, 60, 72))
$BrushD2 = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(235, 190, 120))
$BrushD3 = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(135, 225, 165))
$BrushTxt = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(220, 230, 240))

function Get-TrisText($entry) {
    if ($null -eq $entry) { return '?' }
    $t = $entry.triangulos
    if ($t -is [System.Array]) { return "$($t[0])" }
    if ($null -ne $t.lod0) { return "$($t.lod0)" }
    return '?'
}

$Ids = @($JsonD3.PSObject.Properties | ForEach-Object { $_.Name })
$CompOk = 0
$LodOk = 0

foreach ($id in $Ids) {
    $d3 = $JsonD3.$id
    $d2 = $DatosD2[$id]
    $t2 = Get-TrisText $d2
    $t3 = "$($d3.triangulos[0])"

    # 1) Comparativa D2 vs D3 lado a lado.
    $p2 = Join-Path $DirD2 "${id}_angulo.png"
    if (!(Test-Path -LiteralPath $p2)) { $p2 = Join-Path $DirD2 "${id}_frente.png" }
    $p3 = Join-Path $DirD3 "${id}_isometrica.png"
    if ((Test-Path -LiteralPath $p2) -and (Test-Path -LiteralPath $p3)) {
        $bmp = New-Object Drawing.Bitmap(1288, 524)
        $g = [Drawing.Graphics]::FromImage($bmp)
        $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.FillRectangle($BrushBg, 0, 0, 1288, 524)
        $im2 = [Drawing.Image]::FromFile($p2)
        $im3 = [Drawing.Image]::FromFile($p3)
        try {
            $g.DrawImage($im2, 0, 44, 640, 480)
            $g.DrawImage($im3, 648, 44, 640, 480)
            $g.FillRectangle($BrushSep, 640, 44, 8, 480)
            $g.DrawString("D2 ANTES · $($d3.nombre) ($t2 tris)", $FontTitulo, $BrushD2, 12, 11)
            $g.DrawString("D3 DESPUES · $($d3.nombre) ($t3 tris)", $FontTitulo, $BrushD3, 660, 11)
        } finally {
            $im2.Dispose(); $im3.Dispose(); $g.Dispose()
        }
        $bmp.Save((Join-Path $DirD3 "comparativa_${id}.png"), [Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
        $CompOk++
    }

    # 2) Comparativa LOD0 / LOD1 / LOD2.
    $pl0 = Join-Path $DirD3 "${id}_isometrica.png"
    $pl1 = Join-Path $DirD3 "${id}_lod1.png"
    $pl2 = Join-Path $DirD3 "${id}_lod2.png"
    if ((Test-Path -LiteralPath $pl0) -and (Test-Path -LiteralPath $pl1) -and (Test-Path -LiteralPath $pl2)) {
        $bmp = New-Object Drawing.Bitmap(1272, 352)
        $g = [Drawing.Graphics]::FromImage($bmp)
        $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.FillRectangle($BrushBg, 0, 0, 1272, 352)
        $rutas = @($pl0, $pl1, $pl2)
        try {
            for ($i = 0; $i -lt 3; $i++) {
                $im = [Drawing.Image]::FromFile($rutas[$i])
                try {
                    $x = $i * 426
                    $g.DrawImage($im, $x, 36, 420, 315)
                    $g.DrawString("LOD$i · $($d3.triangulos[$i]) tris · $id", $FontSub, $BrushTxt, $x + 8, 9)
                } finally { $im.Dispose() }
            }
        } finally { $g.Dispose() }
        $bmp.Save((Join-Path $DirD3 "lod_${id}.png"), [Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
        $LodOk++
    }
}

# 3) Hojas de contacto (2 hojas x 20 modelos = 40 modelos).
$TW = 300; $TH = 225; $PAD = 8; $HDR = 24; $COLS = 5; $ROWS = 4
for ($h = 0; $h -lt 2; $h++) {
    $ini = $h * 20
    $fin = [Math]::Min($Ids.Count, $ini + 20)
    $cw = $COLS * ($TW + $PAD) + $PAD
    $ch = $ROWS * ($TH + $HDR + $PAD) + $PAD
    $bmp = New-Object Drawing.Bitmap($cw, $ch)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.FillRectangle($BrushBg, 0, 0, $cw, $ch)
    try {
        for ($idx = $ini; $idx -lt $fin; $idx++) {
            $local = $idx - $ini
            $c = $local % $COLS
            $r = [Math]::Floor($local / $COLS)
            $x = $PAD + $c * ($TW + $PAD)
            $y = $PAD + $r * ($TH + $HDR + $PAD)
            $id = $Ids[$idx]
            $d3 = $JsonD3.$id
            $pi = Join-Path $DirD3 "${id}_isometrica.png"
            if (Test-Path -LiteralPath $pi) {
                $im = [Drawing.Image]::FromFile($pi)
                try { $g.DrawImage($im, $x, $y + $HDR, $TW, $TH) } finally { $im.Dispose() }
            }
            $lbl = "$id ($($d3.triangulos[0])/$($d3.triangulos[1])/$($d3.triangulos[2]))"
            $g.DrawString($lbl, $FontSub, $BrushTxt, $x + 4, $y + 4)
        }
    } finally { $g.Dispose() }
    $bmp.Save((Join-Path $DirD3 "contacto_d3_$($h + 1).png"), [Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

Write-Host "COMPARATIVAS_D3_OK: comparativas=$CompOk lod=$LodOk contacto=2"
