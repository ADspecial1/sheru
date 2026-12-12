"""Contact sheet without ffmpeg: python3 tools/sheet.py OUT.png COLS WIDTH frame1.png frame2.png ..."""
import sys
from PIL import Image

out, cols, w = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
ims = [Image.open(p).convert("RGB") for p in sys.argv[4:]]
ims = [i.resize((w, int(i.height * w / i.width))) for i in ims]
h = ims[0].height
rows = (len(ims) + cols - 1) // cols
s = Image.new("RGB", (cols * w, rows * h))
for k, i in enumerate(ims):
    s.paste(i, ((k % cols) * w, (k // cols) * h))
s.save(out)
