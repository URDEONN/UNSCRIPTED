"""Hojas de contacto y codificación de cuadros RGBA reales de Godot."""
from pathlib import Path
import sys
import subprocess

import cv2 as cv
import numpy as np

LOCAL = Path(__file__).resolve().parents[2] / ".local/sprint_02a"


def hoja(celdas, destino, columnas):
    while len(celdas) % columnas:
        celdas.append(np.zeros_like(celdas[0]))
    filas = [np.hstack(celdas[i:i+columnas]) for i in range(0, len(celdas), columnas)]
    if not cv.imwrite(str(destino), np.vstack(filas)):
        raise IOError(destino)


def galeria():
    celdas = []
    rutas = sorted((LOCAL / 'captures').glob('*.png'))
    for origen in rutas:
        im = cv.imread(str(origen))
        if im is None or im.std() < 4 or im.mean() < 8:
            raise ValueError(origen)
        celda = cv.resize(im, (416, 234), interpolation=cv.INTER_AREA)
        celda = cv.copyMakeBorder(celda, 0, 24, 0, 0, cv.BORDER_CONSTANT, value=(26, 31, 30))
        cv.putText(celda, origen.stem, (9, 251), cv.FONT_HERSHEY_SIMPLEX, .49, (195, 218, 210))
        celdas.append(celda)
    if not set(range(1, 33)).issubset({int(p.stem.split('_')[0]) for p in rutas}):
        raise ValueError("Faltan tomas")
    hoja(celdas, LOCAL / "comparisons/galeria.jpg", 4)
    print("GALERIA_VALIDADA", len(rutas))


def video(indice, bruto):
    import imageio_ffmpeg as ff
    nombre = ['general', 'arquitectura', 'obra', 'movimiento'][indice-1]
    total = 30 * [45, 32, 32, 24][indice-1]
    salida = LOCAL / "videos" / (nombre + ".mp4")
    if bruto.stat().st_size != total * 1920 * 1080 * 4:
        raise ValueError("Tamaño de secuencia inesperado")
    subprocess.run([ff.get_ffmpeg_exe(), '-v', 'error', '-y', '-f', 'rawvideo', '-pixel_format',
                    'rgba', '-video_size', '1920x1080', '-framerate', '30', '-i', str(bruto),
                    '-an', '-c:v', 'libx264', '-threads', '4', '-preset', 'veryfast', '-crf', '16',
                    '-pix_fmt', 'yuv420p', '-movflags', '+faststart', str(salida)], check=True)
    lector = cv.VideoCapture(str(salida))
    if lector.get(cv.CAP_PROP_FPS) != 30:
        raise ValueError("FPS incorrectos")
    celdas = []
    previa = None
    quieto = 0
    for i in range(total):
        ok, im = lector.read()
        if not ok or im.shape[:2] != (1080, 1920):
            raise ValueError(f"Cuadro ausente o corrupto {i}")
        celda = cv.resize(im, (352, 198), interpolation=cv.INTER_AREA)
        quieto = quieto + 1 if np.array_equal(celda, previa) else 0
        if celda.mean() < 8 or celda.std() < 4 or quieto >= 30:
            raise ValueError(f"Cuadro negro o congelado {i}")
        if i % 60 == 0 or i == total-1:
            celdas.append(celda)
        previa = celda
    if lector.read()[0]:
        raise ValueError("Sobran cuadros")
    lector.release()
    hoja(celdas, salida.with_suffix('.jpg'), 4)
    print('VIDEO_VALIDADO', nombre, total, '1080p30')


if __name__ == '__main__':
    if len(sys.argv) == 1:
        galeria()
    else:
        video(int(sys.argv[1]), Path(sys.argv[2]))
