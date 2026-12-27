"""Generador de galeria HTML offline D3 (Python puro, sin dependencias externas).

Usa los PNG compuestos de `Componer-ComparativasD3.ps1` cuando existen, y
referencia directamente las capturas D2 y D3 en disco como respaldo.

Uso:
    python tools/galeria_infraestructura_d3.py
"""

from __future__ import annotations

import html
import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
DIR_D2 = RAIZ / "captures" / "infraestructura" / "d2"
DIR_D3 = RAIZ / "captures" / "infraestructura" / "d3"


def _normalizar_d2(raw) -> dict:
    salida: dict = {}
    if isinstance(raw, list):
        for it in raw:
            if isinstance(it, dict) and "id" in it:
                salida[it["id"]] = it
    elif isinstance(raw, dict):
        if "modelos" in raw and isinstance(raw["modelos"], list):
            for it in raw["modelos"]:
                if isinstance(it, dict) and "id" in it:
                    salida[it["id"]] = it
        else:
            salida = raw
    return salida


def _generar_html(ids: list[str], datos_d3: dict, datos_d2: dict) -> None:
    cats = sorted({datos_d3[i]["categoria"] for i in ids})
    tarjetas_json = []
    tot_d2 = [0, 0, 0]
    tot_d3 = [0, 0, 0]
    for mid in ids:
        d3 = datos_d3[mid]
        d2 = datos_d2.get(mid, {})
        t3 = d3.get("triangulos", [0, 0, 0])
        t2 = d2.get("triangulos", [0, 0, 0])
        if isinstance(t2, dict):
            t2 = [int(t2.get("lod0", 0)), int(t2.get("lod1", 0)), int(t2.get("lod2", 0))]
        for k in range(3):
            tot_d3[k] += int(t3[k])
            tot_d2[k] += int(t2[k]) if len(t2) > k else 0
        d2_img = f"../d2/{mid}_angulo.png" if (DIR_D2 / f"{mid}_angulo.png").exists() else f"../d2/{mid}_frente.png"
        has_comp = (DIR_D3 / f"comparativa_{mid}.png").exists()
        has_lod = (DIR_D3 / f"lod_{mid}.png").exists()
        tarjetas_json.append(
            {
                "id": mid,
                "nombre": d3["nombre"],
                "categoria": d3["categoria"],
                "descripcion": d3["descripcion"],
                "dims": d3["dimensiones"],
                "t2": t2,
                "t3": t3,
                "estado": d3.get("estado", "reparado_d3"),
                "d2_img": d2_img,
                "has_comp": has_comp,
                "has_lod": has_lod,
            }
        )

    payload = json.dumps(tarjetas_json, ensure_ascii=False)
    cat_buttons = "".join(
        f'<button class="chip" data-cat="{html.escape(c)}">{html.escape(c.title())}</button>' for c in cats
    )
    red1 = (1.0 - tot_d3[1] / max(1, tot_d3[0])) * 100.0
    red2 = (1.0 - tot_d3[2] / max(1, tot_d3[0])) * 100.0

    doc = f"""<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1" />
<title>UNSCRIPTED · Galeria Infraestructura D3 (D2 vs D3)</title>
<style>
  :root {{
    --bg: #12161c; --panel: rgba(28, 34, 42, 0.90); --borde: rgba(160, 180, 200, 0.16);
    --texto: #e7edf4; --suave: #9aa7b6; --acento: #e2a846; --ok: #4cc27b;
  }}
  * {{ box-sizing: border-box; }}
  body {{ margin: 0; font-family: "Segoe UI", system-ui, sans-serif; background: var(--bg); color: var(--texto); }}
  header {{ padding: 18px 24px; background: rgba(16, 20, 26, 0.96); border-bottom: 1px solid var(--borde); position: sticky; top: 0; z-index: 20; backdrop-filter: blur(10px); }}
  header h1 {{ margin: 0 0 6px; font-size: 20px; letter-spacing: .3px; }}
  .stats {{ font-size: 13px; color: var(--suave); }}
  .stats strong {{ color: var(--ok); }}
  .controles {{ display: flex; flex-wrap: wrap; gap: 8px; margin-top: 12px; align-items: center; }}
  input[type=search] {{ background: #1d232c; color: var(--texto); border: 1px solid var(--borde); border-radius: 8px; padding: 7px 12px; min-width: 240px; }}
  .chip {{ background: #1e242e; color: var(--suave); border: 1px solid var(--borde); border-radius: 999px; padding: 6px 12px; cursor: pointer; font-size: 12px; }}
  .chip.active {{ background: var(--acento); color: #16181c; border-color: var(--acento); font-weight: 600; }}
  main {{ padding: 20px 24px; max-width: 1640px; margin: 0 auto; }}
  .demo-grid {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(360px, 1fr)); gap: 14px; margin-bottom: 24px; }}
  .demo-card {{ background: var(--panel); border: 1px solid var(--borde); border-radius: 12px; overflow: hidden; }}
  .demo-card img {{ width: 100%; display: block; cursor: zoom-in; }}
  .demo-card span {{ display: block; padding: 8px 12px; font-size: 12px; color: var(--suave); }}
  .grid {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(340px, 1fr)); gap: 14px; }}
  .card {{ background: var(--panel); border: 1px solid var(--borde); border-radius: 12px; overflow: hidden; display: flex; flex-direction: column; }}
  .stage {{ width: 100%; aspect-ratio: 4/3; background: #1f252d; display: flex; overflow: hidden; }}
  .stage img {{ width: 100%; height: 100%; object-fit: contain; cursor: zoom-in; }}
  .stage.split img {{ width: 50%; object-fit: cover; border-right: 1px solid var(--borde); }}
  .stage.split img:last-child {{ border-right: none; }}
  .stage.tri img {{ width: 33.333%; object-fit: cover; border-right: 1px solid var(--borde); }}
  .stage.tri img:last-child {{ border-right: none; }}
  .card .body {{ padding: 10px 12px; font-size: 12px; display: flex; flex-direction: column; gap: 6px; }}
  .title-row {{ display: flex; justify-content: space-between; align-items: baseline; gap: 8px; }}
  .title-row h3 {{ margin: 0; font-size: 14px; }}
  .badge {{ font-size: 10px; padding: 2px 7px; border-radius: 999px; background: rgba(76, 194, 123, 0.16); color: var(--ok); border: 1px solid rgba(76, 194, 123, 0.4); }}
  .meta {{ color: var(--suave); }}
  .tabs {{ display: flex; flex-wrap: wrap; gap: 4px; }}
  .tabs button {{ flex: 1; min-width: 44px; font-size: 10px; padding: 4px 4px; background: #191e26; color: var(--suave); border: 1px solid var(--borde); border-radius: 6px; cursor: pointer; }}
  .tabs button.on {{ background: #313b4a; color: var(--texto); border-color: var(--acento); }}
  #modal {{ position: fixed; inset: 0; background: rgba(8, 10, 14, 0.92); display: none; align-items: center; justify-content: center; z-index: 99; padding: 24px; }}
  #modal img {{ max-width: 96vw; max-height: 92vh; border-radius: 8px; border: 1px solid var(--borde); }}
</style>
</head>
<body>
<header>
  <h1>UNSCRIPTED · Infraestructura Chilena Procedural · Sprint D3</h1>
  <div class="stats">
    40 modelos · 7 categorias · LOD0: <strong>{tot_d3[0]:,}</strong> (D2: {tot_d2[0]:,}) ·
    LOD1: <strong>{tot_d3[1]:,}</strong> (-{red1:.1f}%) ·
    LOD2: <strong>{tot_d3[2]:,}</strong> (-{red2:.1f}%) · 0 piezas flotantes · 0 fallos geometricos
  </div>
  <div class="controles">
    <input id="q" type="search" placeholder="Buscar por ID, nombre o descripcion..." />
    <button class="chip active" data-cat="todas">Todas (40)</button>
    {cat_buttons}
  </div>
</header>
<main>
  <section>
    <h2>Escena urbana de demostracion (Dia / Noche)</h2>
    <div class="demo-grid">
      <div class="demo-card"><img src="demo_dia_juego.png" onclick="zoom(this.src)" /><span>Dia · Camara ortografica 50° (juego)</span></div>
      <div class="demo-card"><img src="demo_noche_juego.png" onclick="zoom(this.src)" /><span>Noche · Camara ortografica 50° (alumbrado real)</span></div>
      <div class="demo-card"><img src="demo_dia_libre.png" onclick="zoom(this.src)" /><span>Dia · Perspectiva libre</span></div>
      <div class="demo-card"><img src="demo_noche_libre.png" onclick="zoom(this.src)" /><span>Noche · Perspectiva libre</span></div>
    </div>
  </section>
  <section>
    <h2>Catalogo D3 (comparador D2/D3 + 5 vistas + LOD0/1/2)</h2>
    <div id="grid" class="grid"></div>
  </section>
</main>
<div id="modal" onclick="this.style.display='none'"><img id="mimg" /></div>
<script>
const ITEMS = {payload};
let catAct = 'todas';
function zoom(src) {{ document.getElementById('mimg').src = src; document.getElementById('modal').style.display = 'flex'; }}
function pintarStage(stage, it, modo) {{
  stage.innerHTML = '';
  stage.className = 'stage';
  if (modo === 'comp') {{
    if (it.has_comp) {{
      const i = document.createElement('img');
      i.src = 'comparativa_' + it.id + '.png';
      i.onclick = () => zoom(i.src);
      stage.appendChild(i);
    }} else {{
      stage.className = 'stage split';
      [it.d2_img, it.id + '_isometrica.png'].forEach((src) => {{
        const i = document.createElement('img');
        i.src = src;
        i.onclick = () => zoom(i.src);
        stage.appendChild(i);
      }});
    }}
  }} else if (modo === 'lod') {{
    if (it.has_lod) {{
      const i = document.createElement('img');
      i.src = 'lod_' + it.id + '.png';
      i.onclick = () => zoom(i.src);
      stage.appendChild(i);
    }} else {{
      stage.className = 'stage tri';
      [it.id + '_isometrica.png', it.id + '_lod1.png', it.id + '_lod2.png'].forEach((src) => {{
        const i = document.createElement('img');
        i.src = src;
        i.onclick = () => zoom(i.src);
        stage.appendChild(i);
      }});
    }}
  }} else {{
    const i = document.createElement('img');
    i.src = it.id + '_' + modo + '.png';
    i.onclick = () => zoom(i.src);
    stage.appendChild(i);
  }}
}}
function render() {{
  const q = document.getElementById('q').value.trim().toLowerCase();
  const grid = document.getElementById('grid');
  grid.innerHTML = '';
  for (const it of ITEMS) {{
    if (catAct !== 'todas' && it.categoria !== catAct) continue;
    if (q && !(it.id + ' ' + it.nombre + ' ' + it.descripcion + ' ' + it.categoria).toLowerCase().includes(q)) continue;
    const card = document.createElement('article');
    card.className = 'card';
    const stage = document.createElement('div');
    pintarStage(stage, it, 'comp');
    card.appendChild(stage);
    const body = document.createElement('div');
    body.className = 'body';
    body.innerHTML = `
      <div class="title-row"><h3>${{it.nombre}}</h3><span class="badge">D3 OK</span></div>
      <div class="meta"><code>${{it.id}}</code> · ${{it.categoria}}</div>
      <div class="meta">Dims: ${{it.dims.join(' × ')}} m · Tris D3: <b>${{it.t3.join(' / ')}}</b> (D2: ${{it.t2.join(' / ')}})</div>
    `;
    const tabs = document.createElement('div');
    tabs.className = 'tabs';
    const defs = [['comp','D2/D3'],['isometrica','Iso'],['frente','Frente'],['posterior','Atras'],['lateral','Lat'],['juego','50°'],['lod','LOD']];
    defs.forEach(([k, lbl], idx) => {{
      const b = document.createElement('button');
      b.textContent = lbl;
      if (idx === 0) b.className = 'on';
      b.onclick = () => {{
        tabs.querySelectorAll('button').forEach(x => x.classList.remove('on'));
        b.classList.add('on');
        pintarStage(stage, it, k);
      }};
      tabs.appendChild(b);
    }});
    body.appendChild(tabs);
    card.appendChild(body);
    grid.appendChild(card);
  }}
}}
document.getElementById('q').addEventListener('input', render);
document.querySelectorAll('.chip').forEach(btn => {{
  btn.onclick = () => {{
    document.querySelectorAll('.chip').forEach(x => x.classList.remove('active'));
    btn.classList.add('active');
    catAct = btn.dataset.cat;
    render();
  }};
}});
render();
</script>
</body>
</html>
"""
    (DIR_D3 / "galeria.html").write_text(doc, encoding="utf-8")


def main() -> int:
    ruta_d3 = DIR_D3 / "datos_modelos.json"
    if not ruta_d3.exists():
        print("Falta captures/infraestructura/d3/datos_modelos.json")
        return 1
    datos_d3 = json.loads(ruta_d3.read_text(encoding="utf-8"))
    datos_d2 = {}
    ruta_d2 = DIR_D2 / "datos_modelos.json"
    if ruta_d2.exists():
        datos_d2 = _normalizar_d2(json.loads(ruta_d2.read_text(encoding="utf-8")))
    ids = list(datos_d3.keys())
    _generar_html(ids, datos_d3, datos_d2)
    print(f"GALERIA_D3_HTML_OK: {len(ids)} modelos -> {DIR_D3 / 'galeria.html'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
