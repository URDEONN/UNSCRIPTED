"""Análisis exclusivamente local. VideoCapture decodifica solo la pista visual."""
import hashlib
import json
from pathlib import Path

import cv2 as cv
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'references/environment/reference_01.mp4'
OUT = ROOT / 'references/analysis'


def stats(image):
    gray = cv.cvtColor(image, cv.COLOR_BGR2GRAY)
    sat = cv.cvtColor(image, cv.COLOR_BGR2HSV)[:, :, 1]
    return dict(y=float(gray.mean()), contraste=float(gray.std()),
                y10_50_90=np.percentile(gray, [10, 50, 90]).tolist(),
                sat=float(sat.mean() / 255), sombras=float((gray < 55).mean()),
                bordes=float(cv.Canny(gray, 55, 110).mean() / 255),
                detalle=float(cv.Laplacian(gray, cv.CV_32F).std()))


def palette(im):
    cv.setRNGSeed(81)
    rgb = np.float32(im[::3, ::3, ::-1].reshape(-1, 3))
    _, labels, colors = cv.kmeans(rgb, 12, None, (3, 40, 0.2), 3, cv.KMEANS_PP_CENTERS)
    return {'#%02x%02x%02x' % tuple(c): round(float((labels == i).mean()), 4)
            for i, c in enumerate(colors.round().astype(int))}


def motion(frames, bg, road, fps):
    tracks, diff = [], []
    prev = bg
    for n, frame in enumerate(frames):
        diff.append(float(cv.absdiff(frame, prev).mean()))
        prev = frame
        mask = ((cv.absdiff(frame, bg).max(axis=2) > 36) & road).astype('uint8')
        blobs = cv.morphologyEx(mask, cv.MORPH_CLOSE, np.ones((7, 7), 'uint8'))
        _, _, boxes, centers = cv.connectedComponentsWithStats(blobs)
        for (_, _, w, h, area), (x, y) in zip(boxes[1:], centers[1:]):
            if area < 165 or w > 140 or h > 100:
                continue
            choices = [(np.hypot(x - row[-1][1], y - row[-1][2]), i)
                       for i, row in enumerate(tracks) if row[-1][0] == n - 1]
            distance, index = min(choices, default=(999, 0))
            if distance > 24:
                index = len(tracks)
                tracks.append([])
            tracks[index].append([n, round(float(x), 1), round(float(y), 1), int(w), int(h)])
    valid = [row for row in tracks if len(row) >= 12]
    (OUT / 'trayectorias.json').write_text(json.dumps(valid))
    for row in valid:
        a = np.array(row)
        speed = np.linalg.norm(a[8:, 1:3] - a[:-8, 1:3], axis=1) * fps / 8
        print('tramo', row[0][:3], row[-1][:3], 'px/s', round(np.median(speed)),
              'caja', np.median(a[:, 3:], axis=0))
    return float(np.median(diff[1:]))


def main():
    OUT.mkdir(exist_ok=True)
    cap = cv.VideoCapture(str(SOURCE))
    fps = cap.get(cv.CAP_PROP_FPS)
    frames = []
    while True:
        ok, frame = cap.read()
        if not ok:
            break
        frames.append(frame)
    cap.release()
    assert len(frames) == 330 and fps == 30 and all(f.shape == (720, 720, 3) for f in frames)
    thumbs = []
    for i in [*range(0, 330, 30), 329]:
        cv.imwrite(str(OUT / f'{i:03}.png'), frames[i])
        thumbs.append(cv.resize(frames[i], (240, 240), interpolation=cv.INTER_AREA))
    cv.imwrite(str(OUT / 'contacto.png'), np.vstack([np.hstack(thumbs[i:i+4]) for i in (0, 4, 8)]))
    bg = np.uint8(np.median(frames[::6], axis=0))
    cv.imwrite(str(OUT / 'mediana.png'), bg)
    y = cv.cvtColor(bg, cv.COLOR_BGR2GRAY)
    sat = cv.cvtColor(bg, cv.COLOR_BGR2HSV)[:, :, 1]
    road = np.zeros_like(y)
    cv.fillPoly(road, [np.int32([(121,0),(195,0),(259,229),(302,299),(375,365),
                (474,402),(565,418),(719,412),(719,456),(511,457),(391,430),
                (302,393),(235,327),(177,205)])], 1)
    road = road.astype(bool)
    texture = cv.blur(cv.absdiff(y, cv.blur(y, (7,7))), (19,19))
    data = dict(sha256=hashlib.sha256(SOURCE.read_bytes()).hexdigest(), fps=fps,
                segundos=len(frames)/fps, forma=bg.shape, **stats(bg), paleta=palette(bg),
                via=float(road.mean()), claros=float(((~road) & (texture < 7) & (y > 95)).mean()),
                follaje=float(((~road) & (texture >= 7)).mean()),
                puntos=float(((~road) & (y > 165) & (sat < 105)).mean()),
                cambio=motion(frames, bg, road, fps))
    print(data)
    (OUT / 'medidas.json').write_text(json.dumps(data, indent=2))


if __name__ == '__main__':
    main()
