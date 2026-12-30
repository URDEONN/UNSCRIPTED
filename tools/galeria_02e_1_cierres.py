#!/usr/bin/env python3
"""Genera la galería offline del Sprint 02E.1-B con imágenes en Base64.

Uso:  python tools/galeria_02e_1_cierres.py
Lee captures/02e_1_cierres/*.png, valida que cada PNG sea decodificable
(magic + IHDR + IDAT inflable) y escribe docs/galeria_02e_1_cierres.html
con los datos incrustados (autónomo, sin rutas externas).
"""
import base64
import struct
import sys
import zlib
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
CAPTURAS = RAIZ / "captures" / "02e_1_cierres"
SALIDA = RAIZ / "docs" / "galeria_02e_1_cierres.html"

TITULOS = {
    "01_catalogo": "Catálogo de elementos de cierre",
    "02_panderetas_chilenas": "Panderetas chilenas sobre pendiente",
    "03_perimetro_porton": "Perímetro cerrado con portón abierto",
    "04_panel_catalogo": "Panel del constructor con miniaturas reales",
    "05_preview_valida": "Previsualización fantasma bajo el cursor",
    "06_mundo_real_cierres": "Mundo rural real: cierre construido con el constructor",
    "07_interfaz_mundo_real": "Interfaz del constructor sobre el mundo real",
}


def png_valido(ruta: Path) -> tuple[bool, str]:
    """Verifica estructura PNG: magic, IHDR y que IDAT infle sin error."""
    try:
        datos = ruta.read_bytes()
    except OSError as exc:
        return False, str(exc)
    if len(datos) < 33 or datos[:8] != b"\x89PNG\r\n\x1a\n":
        return False, "firma PNG inválida"
    pos = 8
    idat = b""
    while pos + 8 <= len(datos):
        largo = struct.unpack(">I", datos[pos:pos + 4])[0]
        tipo = datos[pos + 4:pos + 8]
        cuerpo = datos[pos + 8:pos + 8 + largo]
        if len(cuerpo) < largo:
            return False, "chunk truncado"
        if tipo == b"IHDR":
            if largo != 13:
                return False, "IHDR inválido"
        elif tipo == b"IDAT":
            idat += cuerpo
        elif tipo == b"IEND":
            break
        pos += 12 + largo
    if not idat:
        return False, "sin datos de imagen"
    try:
        zlib.decompress(idat)
    except zlib.error as exc:
        return False, f"IDAT no decodificable: {exc}"
    return True, "ok"


def principal() -> int:
    if not CAPTURAS.is_dir():
        print(f"No existe {CAPTURAS}; ejecuta primero las capturas.")
        return 1
    figuras = []
    fallos = []
    for png in sorted(CAPTURAS.glob("*.png")):
        ok, motivo = png_valido(png)
        if not ok:
            fallos.append(f"{png.name}: {motivo}")
            continue
        crudo = base64.b64encode(png.read_bytes()).decode("ascii")
        titulo = TITULOS.get(png.stem, png.stem.replace("_", " "))
        figuras.append(
            f'      <figure><figcaption>{titulo}</figcaption>'
            f'<img src="data:image/png;base64,{crudo}" alt="{titulo}"></figure>'
        )
    if not figuras:
        print("No hay capturas válidas.")
        return 1
    cuerpo = "\n".join(figuras)
    html = f"""<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<title>UNSCRIPTED · Galería 02E.1-B Reparación del constructor de cierres</title>
<style>
  body {{ background:#15191a; color:#cfd6da; font-family:system-ui,sans-serif; margin:0; padding:24px; }}
  h1 {{ color:#ffd79d; font-weight:600; }}
  .grid {{ display:grid; grid-template-columns:repeat(auto-fill,minmax(520px,1fr)); gap:20px; }}
  figure {{ margin:0; background:#1d2326; border:1px solid #2c3438; border-radius:10px; padding:10px; }}
  figcaption {{ font-size:13px; color:#ffd79d; margin-bottom:8px; }}
  img {{ width:100%; display:block; border-radius:6px; }}
  .nota {{ color:#8b959b; font-size:13px; margin-top:16px; }}
</style>
</head>
<body>
<h1>UNSCRIPTED — Sprint 02E.1-B · Reparación del constructor de cierres</h1>
<p class="nota">{len(figuras)} capturas verificadas (PNG decodificable). Imágenes incrustadas en Base64: este archivo es autónomo.</p>
<div class="grid">
{cuerpo}
</div>
</body>
</html>
"""
    SALIDA.write_text(html, encoding="utf-8")
    for f in fallos:
        print(f"INVALIDA {f}")
    print(f"Galería escrita en {SALIDA.relative_to(RAIZ)} ({len(figuras)} imágenes, {len(fallos)} inválidas)")
    return 1 if fallos else 0


if __name__ == "__main__":
    sys.exit(principal())
