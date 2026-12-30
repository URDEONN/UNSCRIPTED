#!/usr/bin/env python3
"""Genera la galeria HTML offline autonoma en Base64 para el Sprint 02E.2-C (Builder V3)."""
import base64
import html
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent.parent
CAPTURAS = RAIZ / "captures" / "02e_2_arquitectura"
SALIDA = CAPTURAS / "galeria_02e_2_c.html"

TITULOS = {
    "01_pendiente_25_preview_corte_relleno": "Pendiente 25% — Previsualización no destructiva de corte y relleno",
    "02_pendiente_25_radier_contencion": "Pendiente 25% — Radier de hormigón con faldón de contención",
    "03_pendiente_25_tierra_nivelada": "Pendiente 25% — Tierra natural nivelada con talud suave",
    "04_vista_superior_guias_techo_amarillas": "Vista superior ortográfica — Guías amarillas de techo visibles sobre muros",
    "05_techo_semitransparente_edicion": "Techumbre V3 semitransparente con handles e inspector numérico",
    "06_catalogo_miniaturas_puertas": "Catálogo de miniaturas 3D reales — Puertas (grilla 2 columnas)",
    "07_catalogo_miniaturas_exterior": "Catálogo de miniaturas 3D reales — Exteriores y patios",
    "08_catalogo_miniaturas_terreno": "Catálogo de miniaturas 3D reales — Terreno y cimientos",
    "09_construir_casas_casa_propia_planos": "Barrio02B — CONSTRUIR → CASAS → Casa propia y Mis planos",
    "10_mundo_preparar_terreno_modal": "Barrio02B — Modal de análisis y preparación del terreno",
    "11_mundo_cabana_radier_confirmada": "Barrio02B — Cabaña confirmada sobre radier con colisiones vehiculares",
    "12_construir_suelo_terraformar": "Barrio02B — Acceso a Terraformación desde CONSTRUIR → SUELO",
    "13_casa_2pisos_entrepiso_jardin_completo": "V3.1 — Casa 2 pisos (entrepiso continuo + techo garaje 1° piso + relieve tejas) y jardín completo (piscina, quincho, árboles, banca, farol, buzón)",
    "14_techos_mansarda_mariposa_zinc_relieve": "V3.1 — Nuevos techos: Mansarda en teja, Mariposa en V y Cuatro aguas en zinc emballetado",
    "15_ui_miniaturas_decoraciones_exterior": "V3.1 — Catálogo UI con miniaturas 3D de quincho, piscina, árboles y botón Perím. para 2° piso",
    "16_juego_normal_colision_vehiculo_casa_2pisos": "V3.1 — Juego normal (rural.tscn): vehículo detenido contra casa personalizada de 2 pisos con cimiento elevado",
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
<title>UNSCRIPTED · Sprint 02E.2-C · Builder V3</title>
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
  <h1>UNSCRIPTED · Sprint 02E.2-C · Builder V3</h1>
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
    print(f"GALERIA_02E_2_C_OK {SALIDA} imagenes={len(imagenes)} bytes={SALIDA.stat().st_size}")


if __name__ == "__main__":
    main()
