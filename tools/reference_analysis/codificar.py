"""Codificar únicamente las tomas del motor y verificar todos los cuadros."""
import subprocess
import sys
from pathlib import Path

import cv2 as cv
import imageio_ffmpeg as ff
import numpy as np

from analizar import ROOT


def encode(raw, square):
    name, count, width, height = ('comparacion',330,720,720) if square else ('UNSCRIPTED',900,960,540)
    video = ROOT/'captures/sprint_01/video'
    video.mkdir(exist_ok=True, parents=True)
    target = video / (name+'.mp4')
    assert raw.stat().st_size == width*height*count*4
    command = [ff.get_ffmpeg_exe(),'-hide_banner','-loglevel','error','-y','-f','rawvideo',
               '-pixel_format','rgba','-video_size',f'{width}x{height}','-framerate','30','-i',str(raw),'-an']
    if not square:
        command.extend(['-vf','scale=1920:1080:flags=neighbor'])
    subprocess.run(command+['-c:v','libx264','-threads','4','-preset','veryfast','-crf','15',
                            '-pix_fmt','yuv420p','-movflags','+faststart',str(target)], check=True)
    reader = cv.VideoCapture(str(target))
    assert reader.get(cv.CAP_PROP_FPS)==30
    cells = []
    prev = None
    changes = []
    for i in range(count):
        ok, im = reader.read()
        assert ok and im.shape[:2] == ((720,720) if square else (1080,1920))
        small = cv.resize(im,(224,224) if square else (384,216),interpolation=cv.INTER_AREA)
        if prev is not None:
            changes.append(cv.absdiff(prev, small).mean())
        prev = small
        if i%(30 if square else 60)==0 or i==count-1:
            cells.append(small)
    assert not reader.read()[0] and min(changes)>0
    reader.release()
    cv.imwrite(str(video/(name+'.jpg')),np.vstack([np.hstack(cells[i:i+4]) for i in range(0,len(cells),4)]))
    print(name,count,'cuadros, cambio medio y máximo reducido',np.mean(changes),max(changes))


if __name__=='__main__':
    encode(Path(sys.argv[1]),sys.argv[2]=='cuadrado')
