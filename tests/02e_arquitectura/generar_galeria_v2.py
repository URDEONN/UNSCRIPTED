#!/usr/bin/env python3
"""Genera la galeria HTML offline autonoma en Base64 para el Sprint 02E.1-C (Builder V2)."""
import base64
import html
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent.parent
CAPTURAS = RAIZ / "captures" / "02e_1_arquitectura"
SALIDA = CAPTURAS / "galeria_02e_1_c.html"

TITULOS = {
    "01_suelo_irregular_u_ext": "Regresión suelos: planta irregular U + extensión frontal (0 triángulos exteriores)",
    "02_debug_triangulacion": "Capa técnica: contornos de habitaciones, huella real y triangulación",
    "03_suelos_50_pintados": "Suelos tras 50 pintados y área recortada (partición sin superposición)",
    "04_habitaciones_edicion": "Habitaciones contiguas compartiendo muro y handles de edición",
    "05_paredes_handles": "Pared seleccionada con handles de extremos/desplazamiento e inspector",
    "06_puertas_abierta_diagonal": "Puertas en muro frontal y diagonal (marco, umbral, manillas, apertura real)",
    "07_dos_pisos_escalera": "Segundo piso editable y hueco real de escalera",
    "08_techo_compuesto_alas_L": "Techo compuesto en L dividido en 2 alas (sin cubrir el patio)",
    "09_ui_v2_1280x720": "Interfaz Builder V2 verificada en 1280×720",
    "10_ui_v2_1600x900": "Interfaz Builder V2 verificada en 1600×900",
    "11_ui_v2_1920x1080": "Interfaz Builder V2 verificada en 1920×1080",
    "12_cabana_modo_edicion": "Cabaña de madera y zinc — Modo Edición",
    "13_cabana_realista_dia": "Cabaña de madera y zinc — Vista Realista (Día, SSAO)",
    "14_cabana_realista_atardecer": "Cabaña de madera y zinc — Vista Realista (Atardecer)",
    "15_cabana_realista_noche": "Cabaña de madera y zinc — Vista Realista (Noche)",
    "16_mundo_selector_parcelas": "Mundo real Barrio02B — Selector de parcelas y solares",
    "17_mundo_cabana_confirmada": "Mundo real Barrio02B — Cabaña confirmada y vegetación despejada",
    "18_mundo_reapertura_edicion": "Mundo real Barrio02B — Vivienda confirmada reabierta para edición",
}


def main() -> None:
    imagenes = sorted(CAPTURAS.glob("*.png"))
    if not imagenes:
        raise SystemExit(f"No se encontraron PNG en {CAPTURAS}")
    tarjetas = []
    for p in imagenes:
        raw = p.read_bytes()
        if raw[:8] != b"\x89PNG\r\n\x1a\n":
            raise SystemExit(f"PNG invalido: {p}")
        b64 = base64.b64encode(raw).decode("ascii")
        titulo = TITULOS.get(p.stem, p.stem.replace("_", " "))
        tarjetas.append(f"""
        <figure class="card" data-title="{html.escape(titulo)}">
          <img src="data:image/png;base64,{b64}" alt="{html.escape(titulo)}" loading="lazy">
          <figcaption><strong>{html.escape(titulo)}</strong><span>{html.escape(p.name)} · {len(raw)//1024} KB</span></figcaption>
        </figure>""")

    doc = f"""<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<title>UNSCRIPTED · Sprint 02E.1-C · Builder V2</title>
<style>
  :root {{ --bg:#141518; --panel:#1e2024; --text:#f0ead8; --muted:#a8a6a0; --accent:#ffb52e; --border:#383a40; }}
  * {{ box-sizing:border-box; }}
  body {{ margin:0; padding:24px; background:var(--bg); color:var(--text); font-family:'Segoe UI',system-ui,sans-serif; }}
  header {{ max-width:1440px; margin:0 auto 24px; border-bottom:1px solid var(--border); padding-bottom:16px; }}
  h1 {{ margin:0 0 6px; font-size:1.55rem; color:var(--accent); letter-spacing:.02em; }}
  p {{ margin:0; color:var(--muted); max-width:85ch; }}
  .grid {{ max-width:1440px; margin:0 auto; display:grid; grid-template-columns:repeat(auto-fill,minmax(360px,1fr)); gap:16px; }}
  .card {{ margin:0; background:var(--panel); border:1px solid var(--border); border-radius:10px; overflow:hidden; cursor:zoom-in; transition:transform .15s, border-color .15s; }}
  .card:hover {{ transform:translateY(-2px); border-color:var(--accent); }}
  .card img {{ width:100%; display:block; aspect-ratio:16/9; object-fit:cover; }}
  .card figcaption {{ padding:10px 12px; display:flex; flex-direction:column; gap:2px; }}
  .card strong {{ font-size:.92rem; font-weight:600; }}
  .card span {{ font-size:.76rem; color:var(--muted); }}
  .lightbox {{ position:fixed; inset:0; background:rgba(10,11,13,.94); display:none; flex-direction:column; align-items:center; justify-content:center; padding:24px; z-index:99; }}
  .lightbox.open {{ display:flex; }}
  .lightbox img {{ max-width:95vw; max-height:82vh; border:1px solid var(--border); border-radius:8px; }}
  .lb-bar {{ margin-top:14px; display:flex; gap:12px; align-items:center; color:var(--text); }}
  button {{ background:#2c2d31; color:var(--text); border:1px solid var(--border); padding:6px 14px; border-radius:6px; cursor:pointer; }}
  button:hover {{ border-color:var(--accent); color:var(--accent); }}
</style>
</head>
<body>
<header>
  <h1>UNSCRIPTED · Sprint 02E.1-C · Builder V2</h1>
  <p>Galería offline autónoma con {len(imagenes)} capturas reales en Vulkan Forward+ incrustadas en Base64. Haz clic en cualquier imagen para ampliar y navegar con flechas o Escape.</p>
</header>
<main class="grid">{''.join(tarjetas)}</main>
<div class="lightbox" id="lb">
  <img id="lb-img" alt="">
  <div class="lb-bar">
    <button id="prev">← Anterior</button>
    <span id="lb-title"></span>
    <button id="next">Siguiente →</button>
    <button id="close">Cerrar (Esc)</button>
  </div>
</div>
<script>
const cards = [...document.querySelectorAll('.card')];
const lb = document.getElementById('lb');
const lbImg = document.getElementById('lb-img');
const lbTitle = document.getElementById('lb-title');
let idx = 0;
function show(i) {{
  idx = (i + cards.length) % cards.length;
  lbImg.src = cards[idx].querySelector('img').src;
  lbTitle.textContent = (idx + 1) + '/' + cards.length + ' · ' + cards[idx].dataset.title;
  lb.classList.add('open');
}}
cards.forEach((c, i) => c.addEventListener('click', () => show(i)));
document.getElementById('prev').onclick = (e) => {{ e.stopPropagation(); show(idx - 1); }};
document.getElementById('next').onclick = (e) => {{ e.stopPropagation(); show(idx + 1); }};
document.getElementById('close').onclick = () => lb.classList.remove('open');
lb.addEventListener('click', (e) => {{ if (e.target === lb) lb.classList.remove('open'); }});
window.addEventListener('keydown', (e) => {{
  if (!lb.classList.contains('open')) return;
  if (e.key === 'Escape') lb.classList.remove('open');
  if (e.key === 'ArrowLeft') show(idx - 1);
  if (e.key === 'ArrowRight') show(idx + 1);
}});
</script>
</body>
</html>"""
    SALIDA.write_text(doc, encoding="utf-8")
    print(f"GALERIA_02E_1_C_OK {SALIDA} imagenes={len(imagenes)} bytes={SALIDA.stat().st_size}")


if __name__ == "__main__":
    main()
