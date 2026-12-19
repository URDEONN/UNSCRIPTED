"""Compone únicamente capturas locales del juego."""
import sys
import json
import cv2 as cv
import numpy as np
from analizar import ROOT, stats


def hoja(folder, cols):
    paths = sorted(folder.glob('[0-9][0-9]_*.png' if folder.name=='final' else '*.png'))
    cells = []
    data = {}
    for path in paths:
        im = cv.imread(str(path))
        assert im is not None and im.std() > 3
        tile = np.full((232, 368, 3), 24, 'uint8')
        w = round(204 * im.shape[1] / im.shape[0])
        x = (368-w)//2
        tile[:204, x:x+w] = cv.resize(im, (w, 204), interpolation=cv.INTER_AREA)
        cv.putText(tile, path.stem, (10,223), cv.FONT_HERSHEY_SIMPLEX, .5, (210,225,220), 1, cv.LINE_AA)
        cells.append(tile)
        data[path.stem] = stats(im)
    while len(cells) % cols:
        cells.append(np.zeros_like(cells[0]))
    cv.imwrite(str(folder.parent / (folder.name+'.jpg')),
               np.vstack([np.hstack(cells[i:i+cols]) for i in range(0,len(cells),cols)]))
    if folder.name == 'comparisons':
        motion = [cv.imread(str(p)) for p in sorted(folder.glob('movimiento*.png'))]
        data['temporal'] = [float(cv.absdiff(a,b).mean()) for a,b in zip(motion, motion[1:])]
        data['repeticion'] = float(cv.absdiff(motion[0], cv.imread(str(folder/'repetida.png'))).mean())
    (folder / 'metricas.json').write_text(json.dumps(data, indent=2))


if __name__ == '__main__':
    hoja(ROOT/'captures/sprint_01'/sys.argv[1], 5 if sys.argv[1]=='final' else 6)
