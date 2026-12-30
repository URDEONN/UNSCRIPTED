"""Genera la comparativa sin servidor. Python 3.11, Git y Godot 4.8."""
import argparse
import json
import os
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "captures/02e3_arquitectura"
SCENE = Path("scenes/02e_arquitectura/Catalogo02E3.tscn")
BASE = "5dab9168ea7b9b23b8ab9bbe331532fd4366a6c2"


def fotografiar(motor, proyecto, fase):
    def godot(*args):
        subprocess.run([motor, "--path", proyecto, "--audio-driver", "Dummy", *args],
                       env={**os.environ, "GODOT_MCP_NO_BRIDGE": "1"},
                       check=True, timeout=1200)
    godot("--headless", "--import")
    godot("--resolution", "1280x720", SCENE.as_posix(), "--", "capturar", fase)
    godot("-s", "tests/02e_arquitectura/capturar_mejoras_v3_1.gd")
    for foto in (proyecto / "captures/02e_2_arquitectura").glob("1[3-6]_*.png"):
        shutil.copy2(foto, OUT / fase / foto.name)


def regenerar(motor):
    # Extraer únicamente archivos versionados en un directorio temporal.
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp) / "base"
        archivo = Path(tmp) / "base.zip"
        subprocess.run(["git", "archive", "--format=zip", "-o", archivo, BASE],
                       cwd=ROOT, check=True)
        with zipfile.ZipFile(archivo) as z:
            z.extractall(base)
        for nombre in (SCENE.name, "muestrario.gd", "catalogo_02e3.gd"):
            shutil.copy2(ROOT / SCENE.parent / nombre, base / SCENE.parent)

        (OUT / "antes").mkdir(parents=True, exist_ok=True)
        fotografiar(motor, base, "antes")
        shutil.copytree(base / OUT.relative_to(ROOT) / "antes", OUT / "antes", dirs_exist_ok=True)
        fotografiar(motor, ROOT, "despues")
        subprocess.run([motor, "--path", ROOT, "--audio-driver", "Dummy", "-s", "tests/02e_arquitectura/vistas_02e3.gd"], check=True, timeout=1200)


def generar():
    ruta = OUT / "despues"
    fichas = json.loads((ruta / "catalogo.json").read_text(encoding="utf8"))
    for f in sorted(ruta.glob("[0-9]*.png")):
        fichas.append(dict(tipo="Juego", nombre=f.stem[3:].replace("_", " "), id=f.stem[:2],
                           material="Escena completa", archivo=f.name, triangulos=None))
    originales = json.loads((OUT / "antes/catalogo.json").read_text(encoding="utf8"))
    por_archivo = {f["archivo"]: f for f in originales}
    for ficha in fichas:
        categoria = ficha["tipo"]
        clave = ficha["id"]
        if categoria in ("Casas", "Noche"):
            i = int(clave)
            ficha["id"] = f"calle_{i+1:02}"
            ficha["material"] += " / " + ("teja" if i in (1, 4, 7, 8) else "zinc")
        elif categoria == "Puertas":
            ficha["material"] = {"garaje": "Portón seccional", "vidrio": "Hoja vidriada",
                                 "corredera": "Vidrio y perfilería", "metalica": "Metal pintado"}.get(clave, "Carpintería")
        elif categoria == "Ventanas":
            ficha["material"] = "Vidrio y perfilería"
        elif categoria == "Escaleras":
            ficha["material"] = "Escalera " + ficha["nombre"].lower()
        elif categoria == "Techos":
            ficha["material"] = "Teja"
        elif categoria == "Cercos":
            ficha["material"] = {"pandereta":"Hormigón prefabricado", "seto":"Vegetación",
                                 "muro_ladrillo":"Ladrillo","madera":"Madera"}.get(clave, "Cierre modular")
        ficha["original"] = por_archivo.get(ficha["archivo"], {}).get("triangulos")
        foto = ruta / ficha["archivo"]
        if not foto.is_file() or foto.read_bytes()[:8] != b"\x89PNG\r\n\x1a\n":
            raise ValueError(foto)
        ficha["antes"] = (OUT / "antes" / foto.name).is_file()
        if foto.name in por_archivo and not ficha["antes"]:
            raise ValueError("Comparación ausente " + foto.name)
    if sum(f["tipo"] == "Casas" and f["antes"] for f in fichas) != 10:
        raise ValueError("Faltan pares de viviendas")
    html = (ROOT / "tools/galeria_02e3.html").read_text(encoding="utf8")
    (OUT / "galeria.html").write_text(html.replace("/*FICHAS*/[]", json.dumps(fichas)), encoding="utf8")
    print(len(fichas), "fichas,", sum(f["antes"] for f in fichas), "pares")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", help="Regenerar también las capturas")
    args = parser.parse_args()
    if args.godot:
        regenerar(args.godot)
    generar()
