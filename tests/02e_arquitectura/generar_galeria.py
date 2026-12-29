#!/usr/bin/env python3
"""Genera una galeria HTML offline autonoma con imagenes incrustadas en Base64."""
import base64
import html
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent.parent
CAPTURAS = RAIZ / "captures" / "02e_arquitectura"
SALIDA = CAPTURAS / "galeria_02e_arquitectura.html"

TITULOS = {
    "01_parcela_inicial": "Parcela inicial con cuadrícula e interfaz glassmorphism",
    "02_trazado_paredes": "Trazado de paredes y divisiones interiores",
    "03_habitaciones_materiales": "Habitaciones detectadas y materiales de suelo (muros recortados)",
    "04_puertas_ventanas": "Puertas funcionales y ventanas reales con marco y vidrio",
    "05_segundo_piso_escalera": "Segundo piso y hueco real de escalera en losa superior",
    "06_techumbre_cuatro_aguas": "Techumbre a cuatro aguas y encuentro de muros",
    "07_patio_exteriores": "Patio, cobertizo, sendero y acondicionamiento exterior",
    "08_casa_01_economica": "Casa 01 — Vivienda económica (1 piso)",
    "09_casa_02_familiar": "Casa 02 — Vivienda familiar (2 pisos con garaje)",
    "10_casa_03_moderna": "Casa 03 — Vivienda moderna (planta en L, techo plano)",
    "11_casa_04_cabana": "Casa 04 — Cabaña rural chilena (madera y porche)",
    "12_casa_05_pendiente": "Casa 05 — Vivienda en pendiente con cimientos adaptados",
    "13_cinco_viviendas_aerea": "Vista aérea de las 5 viviendas de demostración",
    "14_interfaz_planos": "Interfaz de planos con miniaturas 3D reales",
    "15_noche_ventanas": "Escenario nocturno con iluminación interior en ventanas",
    "16_barrio_real_integrado": "Constructor inyectado dentro de Barrio02B real",
}


def main() -> None:
    imagenes = sorted(CAPTURAS.glob("*.png"))
    if not imagenes:
        raise SystemExit(f"No se encontraron PNG en {CAPTURAS}")
    tarjetas = []
    for p in imagenes:
        raw = p.read_bytes()
        # Verificar cabecera PNG minima.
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
<title>UNSCRIPTED · Sprint 02E-C · Constructor Arquitectónico</title>
<style>
  :root {{ --bg:#16171a; --panel:#202124; --text:#f0ead8; --muted:#a8a6a0; --accent:#ffb52e; --border:#3a3b40; }}
  * {{ box-sizing:border-box; }}
  body {{ margin:0; padding:24px; background:var(--bg); color:var(--text); font-family:'Segoe UI',system-ui,sans-serif; }}
  header {{ max-width:1400px; margin:0 auto 24px; border-bottom:1px solid var(--border); padding-bottom:16px; }}
  h1 {{ margin:0 0 6px; font-size:1.55rem; color:var(--accent); letter-spacing:.02em; }}
  p {{ margin:0; color:var(--muted); max-width:80ch; }}
  .grid {{ max-width:1400px; margin:0 auto; display:grid; grid-template-columns:repeat(auto-fill,minmax(360px,1fr)); gap:16px; }}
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
  <h1>UNSCRIPTED · Sprint 02E-C · Constructor Arquitectónico</h1>
  <p>Galería offline autónoma con {len(imagenes)} capturas reales en Vulkan Forward+ (1280×720) incrustadas en Base64. Haz clic en cualquier imagen para ampliar y navegar.</p>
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
    print(f"GALERIA_02E_C_OK {SALIDA} imagenes={len(imagenes)} bytes={SALIDA.stat().st_size}")


if __name__ == "__main__":
    main()
