"""(needs numpy + Pillow) python3 tools/flicker_diff.py <dir>: pairs <spot>_0.png / _1.png from smooth_probe.gd -> spots with flipping surfaces + flicker.jpg"""
import sys, glob
import numpy as np
from PIL import Image
d = sys.argv[1]; tiles = []
for a in sorted(glob.glob(d + '/*_0.png')):
    A = Image.open(a).convert('RGB'); B = Image.open(a[:-5] + '1.png').convert('RGB')
    x = np.abs(np.asarray(A, int) - np.asarray(B, int)).max(2) > 24
    h, w = x.shape[0] // 16 * 16, x.shape[1] // 16 * 16
    cell = x[:h, :w].reshape(h // 16, 16, w // 16, 16).mean((1, 3))      # share of flipped pixels per 16 px cell: edges stay thin, flips fill
    bad = int((cell > .3).sum()); print('%-12s flipped %.2f%%  bad cells %d%s' % (a.split('/')[-1][:-6], x.mean() * 100, bad, '  <<<' if bad > 3 else ''))
    v = np.asarray(A).copy(); m = np.kron(cell > .3, np.ones((16, 16), bool)); v[:h, :w][m] = (255, 0, 0); tiles.append(Image.fromarray(v).resize((480, 270)))
o = Image.new('RGB', (1920, 270 * ((len(tiles) + 3) // 4)))
for i, t in enumerate(tiles): o.paste(t, (i % 4 * 480, i // 4 * 270))
o.save(d + '/flicker.jpg')
