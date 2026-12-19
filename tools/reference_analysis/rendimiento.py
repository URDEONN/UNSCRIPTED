"""Recalcula resultados y produce una tabla sin rutas, series ni datos personales."""
from collections import defaultdict
from pathlib import Path
from statistics import mean, median
from math import ceil, isclose
import json

DIR = Path(__file__).resolve().parents[2]/"captures/sprint_01/benchmarks"


def report():
    groups = defaultdict(list)
    for name in (DIR/"matriz.txt").read_text().splitlines():
        d = json.loads((DIR/name).read_text(encoding="utf8"))
        c = d["configuracion"]
        assert (d["ancho"], d["alto"], d["calentamiento"], d["vsync"], d["renderer"]) == (1920,1080,120,0,"forward_plus")
        assert (c["semilla"], c["hora"], c["altura"], c["angulo"], c["giro"]) == (37127,1,54,50,0)
        times = sorted(d["serie_ms"])
        n = len(times)
        slow = 1000 / mean(times[-ceil(n/100):])
        assert n == 600 and isclose(slow,d["fps_1_low"]) and isclose(1000/mean(times),d["fps_medio"])
        assert all(isclose(d[f"ms_p{x}"], times[ceil(n*x/100)-1]) for x in [95,99])
        key = ('Baja','Media','Alta')[c['calidad']],c['interna'],c['vehiculos']
        groups[key].append([1000/mean(times),1000/max(times),slow,mean(times),d['ms_p95'],d['ms_p99'],
                            d['memoria_estatica_bytes']/1048576,d['video_bytes']/1048576,
                            d['draw_calls_frame'],c['instancias'],sum(t>16.67 for t in times)])
    assert len(groups)==6
    for key, rows in groups.items():
        print(key, len(rows))
        columns = list(zip(*rows))
        print(' | '.join(f'{median(col):.2f}' for col in columns[:-1]),
              'excesos',sum(columns[-1]), 'peor FPS',min(columns[1]))
        print('fps', [round(v,1) for v in columns[0]], 'p95',list(columns[4]))


if __name__ == '__main__':
    report()
