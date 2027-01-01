"""Genera la galería local con las secuencias reales capturadas por Godot."""

from argparse import ArgumentParser
from html import escape
from json import dumps
from pathlib import Path

VISTAS = {
    "frente": "Frente",
    "espalda": "Espalda",
    "perfil_izquierdo": "Perfil izquierdo",
    "perfil_derecho": "Perfil derecho",
    "isometrica": "Isométrica",
    "cerca": "Cámara cercana",
}
ETAPAS = {"lenta": "Caminata lenta", "normal": "Caminata normal",
          "rapida": "Caminata rápida", "carrera": "Carrera"}
VERSIONES = {"antes": "Base 59778eb", "animaciones": "Sprint 03F"}


def relativo(ruta, raiz):
    return ruta.relative_to(raiz).as_posix()


def secuencias(raiz):
    datos = {}
    for vista in VISTAS:
        versiones = {}
        for clave, titulo in VERSIONES.items():
            archivos = sorted((raiz / clave / "secuencias" / vista).glob("*.png"))
            if archivos:
                versiones[titulo] = [relativo(ruta, raiz) for ruta in archivos]
        if versiones:
            datos[vista] = versiones
    return datos


def fotogramas(raiz):
    secciones = []
    for etapa, nombre in ETAPAS.items():
        figuras = []
        for clave, titulo in VERSIONES.items():
            for ruta in sorted((raiz / clave).glob(f"{etapa}_*.png")):
                descripcion = ruta.stem.split("_", maxsplit=1)[1]
                vista = VISTAS.get(descripcion, descripcion.replace("_", " "))
                etiqueta = escape(f"{titulo} · {vista}")
                url = escape(relativo(ruta, raiz), quote=True)
                figuras.append(
                    f'<figure><a href="{url}"><img loading="lazy" src="{url}" alt="{etiqueta}">'
                    f'</a><figcaption>{etiqueta}</figcaption></figure>'
                )
        if figuras:
            secciones.append(
                f'<details><summary>{escape(nombre)} ({len(figuras)})</summary>'
                f'<div class="fotogramas">{"".join(figuras)}</div></details>'
            )
    return "".join(secciones)


def galeria(raiz):
    datos = secuencias(raiz)
    fotos = fotogramas(raiz)
    if not datos and not fotos:
        raise SystemExit("No hay capturas de Godot. Ejecuta Probar-03F.ps1 -Modo Animaciones.")
    vistas = "".join(f'<option value="{clave}">{VISTAS[clave]}</option>' for clave in datos)
    registros = []
    for clave, titulo in VERSIONES.items():
        ruta = raiz / clave / "movimiento.csv"
        if ruta.is_file():
            registros.append(f'<li><a href="{relativo(ruta, raiz)}">Medidas del esqueleto · {titulo}</a></li>')
    for ruta in sorted((raiz / "barrio").glob("*.png")):
        url = escape(relativo(ruta, raiz), quote=True)
        etiqueta = escape(ruta.stem.replace("_", " "))
        registros.append(f'<li><a href="{url}">{etiqueta}</a></li>')

    portada = """
<label>Vista <select id="vista">@@VISTAS@@</select></label>
<button id="reproducir" type="button">Reproducir</button>
<label>Cuadro <input id="cuadro" type="range" min="0" value="0"><output id="contador"></output></label>
<div id="comparacion" class="comparacion"></div>
""" if datos else ""
    documento = PLANTILLA.replace("@@PORTADA@@", portada)
    documento = documento.replace("@@VISTAS@@", vistas)
    documento = documento.replace("@@FOTOS@@", fotos)
    documento = documento.replace("@@REGISTROS@@", "".join(registros))
    documento = documento.replace("@@DATOS@@", dumps(datos, ensure_ascii=True))
    archivo = raiz / "galeria.html"
    archivo.write_text(documento, encoding="utf-8", newline="\n")
    return archivo


PLANTILLA = """<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Locomoción ciudadana · UNSCRIPTED 03F</title>
<style>
:root{color-scheme:dark;background:#15171b;color:#e6e9ee;font:16px system-ui,sans-serif}
body{max-width:1160px;margin:0 auto;padding:32px 20px}h1{font-size:clamp(24px,4vw,42px);margin:0 0 10px}
p,figcaption{color:#b9c2ce}a{color:#ffce81}button,select{font:inherit;padding:6px 10px}
label,button{margin:6px 12px 6px 0}input{vertical-align:middle;max-width:28vw}
.comparacion,.fotogramas{display:grid;gap:16px;margin:18px 0}
.comparacion{grid-template-columns:repeat(auto-fit,minmax(min(360px,100%),1fr))}
.fotogramas{grid-template-columns:repeat(auto-fit,minmax(220px,1fr))}
figure{margin:0;background:#24282f;border:1px solid #363c46;border-radius:8px;overflow:hidden}
img{display:block;width:100%;aspect-ratio:16/9;object-fit:contain;background:#20242a}
figcaption{padding:8px 12px}details{border-top:1px solid #363c46;padding:12px 0}summary{cursor:pointer}
</style>
</head>
<body>
<h1>Locomoción ciudadana</h1>
<p>UNSCRIPTED 03F · Godot 4.8 · Vulkan · Marcha a 1,25 m/s</p>
@@PORTADA@@
<h2>Capturas por velocidad</h2>
@@FOTOS@@
<ul>@@REGISTROS@@</ul>
<script>
const datos = @@DATOS@@;
const vista = document.querySelector('#vista');
const contenedor = document.querySelector('#comparacion');
const selector = document.querySelector('#cuadro');
const boton = document.querySelector('#reproducir');
const contador = document.querySelector('#contador');
let figuras = [], indice = 0, total = 0, reloj = null;

function mostrar() {
  for (const {foto, archivos} of figuras) foto.src = archivos[indice % archivos.length];
  selector.value = indice;
  contador.value = `${indice + 1}/${total}`;
}
function elegir() {
  contenedor.replaceChildren();
  figuras = [];
  for (const [titulo, archivos] of Object.entries(datos[vista.value])) {
    const figura = document.createElement('figure');
    const foto = document.createElement('img');
    const pie = document.createElement('figcaption');
    foto.alt = `${titulo} · ${vista.selectedOptions[0].text}`;
    pie.textContent = titulo;
    figura.append(foto, pie);
    contenedor.append(figura);
    figuras.push({foto, archivos});
    archivos.forEach(src => { const precarga = new Image(); precarga.src = src; });
  }
  total = Math.max(...figuras.map(({archivos}) => archivos.length));
  indice = 0;
  selector.max = total - 1;
  mostrar();
}
if (vista) {
  elegir();
  vista.addEventListener('change', elegir);
  selector.addEventListener('input', () => { indice = Number(selector.value); mostrar(); });
  boton.addEventListener('click', () => {
    if (reloj !== null) { clearInterval(reloj); reloj = null; boton.textContent = 'Reproducir'; return; }
    reloj = setInterval(() => { indice = (indice + 1) % total; mostrar(); }, 1000 / 15);
    boton.textContent = 'Pausar';
  });
}
</script>
</body>
</html>
"""


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("carpeta", type=Path)
    print(galeria(cli.parse_args().carpeta.resolve()))
