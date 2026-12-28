#!/usr/bin/env python3
"""Genera una galeria HTML offline antes/despues para el Sprint 02D-B.

Uso:  python tools/galeria_viviendas_02d.py
Lee captures/viviendas_02d/{antes,despues}/*.png y escribe
docs/galeria_viviendas_02d.html (las imagenes se referencian con rutas
relativas; abrir el HTML desde la raiz del proyecto).
"""
import html
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
CAPTURAS = RAIZ / "captures" / "viviendas_02d"
SALIDA = RAIZ / "docs" / "galeria_viviendas_02d.html"

TITULOS = {
    "01_barrio_aereo": "Barrio aereo",
    "02_calle_fachadas": "Calle residencial (vista 1)",
    "03_calle_fachadas_este": "Calle residencial (vista 2)",
    "04_r07_pareada": "Viviendas pareadas R07",
    "05_r02_patio": "Casa familiar R02 con patio",
    "06_r01_cabana": "Cabana sureña R01",
    "07_r05_corredor": "Vivienda rural R05 con corredor",
    "08_obras": "Obras en curso",
    "09_fila_sur": "Fila sur de viviendas",
    "10_calle_fondo": "Fondo de calle",
    "11_noche_calle": "Noche: calle",
    "12_noche_ventanas": "Noche: ventanas",
    "13_atardecer": "Atardecer",
}


def listar(fase: str) -> dict:
    d = CAPTURAS / fase
    if not d.is_dir():
        return {}
    return {p.stem: p for p in sorted(d.glob("*.png"))}


def principal(p: Path) -> str:
    return p.relative_to(RAIZ).as_posix()


def main() -> None:
    antes = listar("antes")
    despues = listar("despues")
    nombres = sorted(set(antes) | set(despues))
    filas = []
    for nombre in nombres:
        titulo = TITULOS.get(nombre, nombre.replace("_", " "))
        a = antes.get(nombre)
        d = despues.get(nombre)
        img_a = f'<img src="{html.escape(principal(a))}" loading="lazy">' if a else '<div class="vacio">sin captura</div>'
        img_d = f'<img src="{html.escape(principal(d))}" loading="lazy">' if d else '<div class="vacio">sin captura</div>'
        filas.append(f"""
      <section class="par">
        <h2>{html.escape(titulo)}</h2>
        <div class="imgs">
          <figure><figcaption>Antes</figcaption>{img_a}</figure>
          <figure><figcaption>Despues</figcaption>{img_d}</figure>
        </div>
      </section>""")

    doc = f"""<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<title>UNSCRIPTED · Sprint 02D-B · Arquitectura residencial V3</title>
<style>
  body {{ font-family: 'Segoe UI', system-ui, sans-serif; background: #17181c; color: #d8d4c8; margin: 0; padding: 24px; }}
  h1 {{ font-size: 1.4rem; font-weight: 600; }}
  .nota {{ color: #9a968a; max-width: 70ch; }}
  .par {{ margin: 28px 0; border-top: 1px solid #2c2e35; padding-top: 16px; }}
  .par h2 {{ font-size: 1rem; font-weight: 600; color: #b8b2a2; margin: 0 0 10px; }}
  .imgs {{ display: grid; grid-template-columns: 1fr 1fr; gap: 14px; }}
  figure {{ margin: 0; }}
  figcaption {{ font-size: .78rem; color: #8f8b7e; margin-bottom: 6px; letter-spacing: .04em; text-transform: uppercase; }}
  img {{ width: 100%; display: block; border: 1px solid #2c2e35; image-rendering: auto; }}
  .vacio {{ border: 1px dashed #3a3d46; padding: 60px 0; text-align: center; color: #6a675e; }}
  @media (max-width: 900px) {{ .imgs {{ grid-template-columns: 1fr; }} }}
</style>
</head>
<body>
<h1>UNSCRIPTED · Sprint 02D-B · Arquitectura residencial procedural V3</h1>
<p class="nota">Comparativa antes/despues sobre la misma escena de prueba
(<code>tests/capturas_viviendas_02d.gd</code>, semilla fija, Vulkan Forward+).
Cada vivienda ahora resuelve una receta determinista por id: familia
arquitectonica, materiales, techumbre, vanos, cierres, senderos y accesorios
de patio. Galeria offline: abrir este archivo directamente en el navegador.</p>
{''.join(filas)}
</body>
</html>"""
    SALIDA.write_text(doc, encoding="utf-8")
    print(f"GALERIA_OK {SALIDA} pares={len(nombres)}")


if __name__ == "__main__":
    main()
