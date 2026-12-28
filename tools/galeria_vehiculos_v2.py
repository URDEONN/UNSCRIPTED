"""Generador de galería HTML offline para Vehículos V2 (Python puro, sin dependencias externas).

Uso:
    python tools/galeria_vehiculos_v2.py
"""

from __future__ import annotations

import html
import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
DIR_V2 = RAIZ / "captures" / "vehiculos_v2"
DIR_ANTES = DIR_V2 / "antes"
DIR_RURAL = DIR_V2 / "rural"


def generar() -> None:
    datos_path = DIR_V2 / "datos_vehiculos.json"
    if not datos_path.exists():
        raise SystemExit(f"Falta {datos_path}. Ejecuta primero capturar_galeria_v2.gd")
    datos = json.loads(datos_path.read_text(encoding="utf-8"))
    modelos = datos["modelos"]

    antes_metrics = {}
    if (DIR_ANTES / "metricas_antes.json").exists():
        antes_metrics = json.loads((DIR_ANTES / "metricas_antes.json").read_text(encoding="utf-8"))

    cats = sorted({m["categoria"] for m in modelos})
    cat_buttons = "".join(
        f'<button class="chip" data-cat="{html.escape(c)}">{html.escape(c.title())}</button>' for c in cats
    )

    tot0 = sum(m["tris_lod0"] for m in modelos)
    tot1 = sum(m["tris_lod1"] for m in modelos)
    tot2 = sum(m["tris_lod2"] for m in modelos)
    red1 = (1.0 - tot1 / max(1, tot0)) * 100.0
    red2 = (1.0 - tot2 / max(1, tot0)) * 100.0

    # Sección comparativa Antes/Después de los pilotos
    pilotos_html = []
    for m in modelos:
        pid = m["id"]
        if not (DIR_ANTES / f"id{pid:02d}_frente34.png").exists():
            continue
        t_antes = antes_metrics.get(str(pid), {}).get("triangulos", "?")
        titulo = f"#{pid:02d} {html.escape(m['real'] or m['nombre'])}"
        pilotos_html.append(f"""
        <div class="comp-card">
          <div class="comp-head"><strong>{titulo}</strong><span>Antes: {t_antes} tris → V2 LOD0: {m['tris_lod0']} / LOD1: {m['tris_lod1']} / LOD2: {m['tris_lod2']}</span></div>
          <div class="comp-row">
            <figure><img src="antes/id{pid:02d}_frente34.png" onclick="zoom(this.src)" /><figcaption>Antes · Frente 3/4</figcaption></figure>
            <figure><img src="catalogo/id{pid:02d}_frente34.png" onclick="zoom(this.src)" /><figcaption>V2 · Frente 3/4</figcaption></figure>
            <figure><img src="antes/id{pid:02d}_trasera34.png" onclick="zoom(this.src)" /><figcaption>Antes · Trasera 3/4</figcaption></figure>
            <figure><img src="catalogo/id{pid:02d}_trasera34.png" onclick="zoom(this.src)" /><figcaption>V2 · Trasera 3/4</figcaption></figure>
          </div>
        </div>""")

    rural_html = []
    if DIR_RURAL.exists():
        for png in sorted(DIR_RURAL.glob("*.png")):
            rural_html.append(
                f'<div class="demo-card"><img src="rural/{html.escape(png.name)}" onclick="zoom(this.src)" /><span>{html.escape(png.stem)}</span></div>'
            )

    payload = json.dumps(modelos, ensure_ascii=False)

    doc = f"""<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1" />
<title>UNSCRIPTED · Galería de Vehículos Procedurales V2 (59 modelos)</title>
<style>
  :root {{
    --bg: #11161c; --panel: rgba(25, 31, 40, 0.94); --borde: rgba(160, 180, 200, 0.16);
    --texto: #e7edf4; --suave: #9aa7b6; --acento: #e2a846; --ok: #4cc27b; --warn: #e09648;
  }}
  * {{ box-sizing: border-box; }}
  body {{ margin: 0; font-family: "Segoe UI", system-ui, sans-serif; background: var(--bg); color: var(--texto); }}
  header {{ padding: 16px 24px; background: rgba(15, 20, 26, 0.97); border-bottom: 1px solid var(--borde); position: sticky; top: 0; z-index: 20; backdrop-filter: blur(8px); }}
  header h1 {{ margin: 0 0 6px; font-size: 20px; }}
  .stats {{ font-size: 13px; color: var(--suave); }}
  .stats strong {{ color: var(--ok); }}
  .controles {{ display: flex; flex-wrap: wrap; gap: 8px; margin-top: 10px; align-items: center; }}
  input[type=search] {{ background: #1d232c; color: var(--texto); border: 1px solid var(--borde); border-radius: 8px; padding: 7px 12px; min-width: 240px; }}
  .chip {{ background: #1e242e; color: var(--suave); border: 1px solid var(--borde); border-radius: 999px; padding: 5px 11px; cursor: pointer; font-size: 12px; }}
  .chip.active {{ background: var(--acento); color: #16181c; border-color: var(--acento); font-weight: 600; }}
  main {{ padding: 20px 24px; max-width: 1680px; margin: 0 auto; }}
  h2 {{ font-size: 17px; border-bottom: 1px solid var(--borde); padding-bottom: 6px; margin-top: 26px; }}
  .comp-card {{ background: var(--panel); border: 1px solid var(--borde); border-radius: 12px; padding: 12px; margin-bottom: 14px; }}
  .comp-head {{ display: flex; justify-content: space-between; font-size: 13px; margin-bottom: 8px; gap: 12px; flex-wrap: wrap; }}
  .comp-head span {{ color: var(--suave); }}
  .comp-row {{ display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; }}
  .comp-row figure {{ margin: 0; background: #1d232c; border-radius: 8px; overflow: hidden; }}
  .comp-row img {{ width: 100%; display: block; cursor: zoom-in; }}
  .comp-row figcaption {{ padding: 4px 8px; font-size: 11px; color: var(--suave); text-align: center; }}
  .demo-grid {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(340px, 1fr)); gap: 12px; }}
  .demo-card {{ background: var(--panel); border: 1px solid var(--borde); border-radius: 10px; overflow: hidden; }}
  .demo-card img {{ width: 100%; display: block; cursor: zoom-in; }}
  .demo-card span {{ display: block; padding: 6px 10px; font-size: 12px; color: var(--suave); }}
  .grid {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(330px, 1fr)); gap: 14px; margin-top: 12px; }}
  .card {{ background: var(--panel); border: 1px solid var(--borde); border-radius: 12px; overflow: hidden; display: flex; flex-direction: column; }}
  .stage {{ width: 100%; aspect-ratio: 3/2; background: #1e242c; display: flex; overflow: hidden; }}
  .stage img {{ width: 100%; height: 100%; object-fit: cover; cursor: zoom-in; }}
  .stage.tri img {{ width: 33.333%; border-right: 1px solid var(--borde); }}
  .stage.tri img:last-child {{ border-right: none; }}
  .body {{ padding: 10px 12px; font-size: 12px; display: flex; flex-direction: column; gap: 5px; }}
  .title-row {{ display: flex; justify-content: space-between; align-items: baseline; gap: 8px; }}
  .title-row h3 {{ margin: 0; font-size: 14px; }}
  .badge {{ font-size: 10px; padding: 2px 7px; border-radius: 999px; background: rgba(76,194,123,.16); color: var(--ok); border: 1px solid rgba(76,194,123,.4); }}
  .badge.no {{ background: rgba(224,150,72,.14); color: var(--warn); border-color: rgba(224,150,72,.4); }}
  .meta {{ color: var(--suave); }}
  .tabs {{ display: flex; gap: 4px; flex-wrap: wrap; }}
  .tabs button {{ flex: 1; min-width: 44px; font-size: 10px; padding: 4px; background: #181e26; color: var(--suave); border: 1px solid var(--borde); border-radius: 6px; cursor: pointer; }}
  .tabs button.on {{ background: #313b4a; color: var(--texto); border-color: var(--acento); }}
  #modal {{ position: fixed; inset: 0; background: rgba(8,10,14,.92); display: none; align-items: center; justify-content: center; z-index: 99; padding: 24px; }}
  #modal img {{ max-width: 96vw; max-height: 92vh; border-radius: 8px; border: 1px solid var(--borde); }}
  @media (max-width: 900px) {{ .comp-row {{ grid-template-columns: repeat(2, 1fr); }} }}
</style>
</head>
<body>
<header>
  <h1>UNSCRIPTED · Vehículos Procedurales V2 (Sprint 02D-A)</h1>
  <div class="stats">
    59 modelos · LOD0 total: <strong>{tot0:,}</strong> ·
    LOD1: <strong>{tot1:,}</strong> (−{red1:.1f}%) ·
    LOD2: <strong>{tot2:,}</strong> (−{red2:.1f}%) ·
    Fallos geom.: <strong>{datos.get('fallos_geom', 0)}</strong>
  </div>
  <div class="controles">
    <input id="q" type="search" placeholder="Buscar por ID, nombre, referencia o categoría..." />
    <button class="chip active" data-cat="todas">Todas (59)</button>
    <button class="chip" data-cat="_pilotos">Pilotos</button>
    {cat_buttons}
  </div>
</header>
<main>
  <section>
    <h2>Comparativa Antes vs V2 — Vehículos Piloto</h2>
    {"".join(pilotos_html)}
  </section>
  {f'<section><h2>Tercera persona dentro de rural.tscn</h2><div class="demo-grid">{"".join(rural_html)}</div></section>' if rural_html else ''}
  <section>
    <h2>Catálogo completo (59 modelos · Frente / Trasera 3/4 / Trasera / LOD0-1-2 / Variantes)</h2>
    <div id="grid" class="grid"></div>
  </section>
</main>
<div id="modal" onclick="this.style.display='none'"><img id="mimg" /></div>
<script>
const ITEMS = {payload};
let catAct = 'todas';
function zoom(src) {{ document.getElementById('mimg').src = src; document.getElementById('modal').style.display = 'flex'; }}
function pad(n) {{ return String(n).padStart(2, '0'); }}
function pintarStage(stage, it, modo) {{
  stage.innerHTML = '';
  stage.className = 'stage';
  const id = pad(it.id);
  if (modo === 'lod') {{
    stage.className = 'stage tri';
    ['frente34', 'lod1', 'lod2'].forEach(suf => {{
      const img = document.createElement('img');
      img.src = `catalogo/id${{id}}_${{suf}}.png`;
      img.onclick = () => zoom(img.src);
      stage.appendChild(img);
    }});
  }} else if (modo === 'vars') {{
    stage.className = 'stage tri';
    it.variantes.forEach(vv => {{
      const img = document.createElement('img');
      img.src = `catalogo/${{vv.img}}`;
      img.title = vv.etiqueta;
      img.onclick = () => zoom(img.src);
      stage.appendChild(img);
    }});
  }} else {{
    const img = document.createElement('img');
    img.src = `catalogo/id${{id}}_${{modo}}.png`;
    img.onclick = () => zoom(img.src);
    stage.appendChild(img);
  }}
}}
function render() {{
  const q = document.getElementById('q').value.trim().toLowerCase();
  const grid = document.getElementById('grid');
  grid.innerHTML = '';
  for (const it of ITEMS) {{
    if (catAct === '_pilotos' && !it.es_piloto) continue;
    else if (catAct !== 'todas' && catAct !== '_pilotos' && it.categoria !== catAct) continue;
    const hay = (it.id + ' ' + it.nombre + ' ' + it.real + ' ' + it.categoria + ' ' + it.familia).toLowerCase();
    if (q && !hay.includes(q)) continue;
    const card = document.createElement('article');
    card.className = 'card';
    const stage = document.createElement('div');
    pintarStage(stage, it, 'frente34');
    card.appendChild(stage);
    const body = document.createElement('div');
    body.className = 'body';
    const titulo = it.real ? `${{it.real}}` : it.nombre;
    const badge = it.trafico ? '<span class="badge">tráfico</span>' : '<span class="badge no">servicio</span>';
    body.innerHTML = `
      <div class="title-row"><h3>#${{pad(it.id)}} ${{titulo}}</h3>${{badge}}</div>
      <div class="meta">${{it.categoria}} · ${{it.largo.toFixed(2)}}×${{it.ancho.toFixed(2)}}×${{it.techo.toFixed(2)}} m · Batalla ${{it.batalla.toFixed(2)}} m · ${{it.ejes}} ejes</div>
      <div class="meta">LOD0: <b>${{it.tris_lod0}}</b> (+${{it.tris_cristal}} crist.) · LOD1: <b>${{it.tris_lod1}}</b> · LOD2: <b>${{it.tris_lod2}}</b></div>
      <div class="meta">Patente: <code>${{it.matricula}}</code> · Llanta: ${{it.llanta_var}} · Año: ${{it.anio}}</div>
    `;
    const tabs = document.createElement('div');
    tabs.className = 'tabs';
    const defs = [['frente34','Frente'],['trasera34','Tras. 3/4'],['trasera','Trasera'],['lod','LOD0/1/2']];
    if (it.variantes && it.variantes.length) defs.push(['vars','Vars']);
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
    out = DIR_V2 / "galeria.html"
    out.write_text(doc, encoding="utf-8")
    print(f"GALERIA_OK {out} ({len(modelos)} modelos)")


if __name__ == "__main__":
    generar()
