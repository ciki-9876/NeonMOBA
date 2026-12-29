"""涂黑考卷: can you tell whose skill it is without colour and without the hero?
   python3 tools/fx_quiz.py <dir with q_<hero>.png of sim/quiz_fx.gd> <out.jpg> <seed> hero,hero,...
For every skill the moment with the most drawing in it, in grey, numbered in random order; the answers go to <out>.txt"""
import sys, random, numpy as np
from PIL import Image, ImageDraw, ImageFont
d, out, seed, heroes = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4].split(",")
W, H = 330, 300; cells = []
import glob
fp = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
fp = fp if glob.glob(fp) else sorted(glob.glob("/home/claude/neonmoba/art/fonts/*.*tf") + glob.glob("/usr/share/fonts/**/*.ttf", recursive=True))[0]
detail = lambda a: (np.abs(np.diff(a, axis=0)).sum(-1).clip(0, 160).sum() + np.abs(np.diff(a, axis=1)).sum(-1).clip(0, 160).sum())
for h in heroes:
    im = np.asarray(Image.open(f"{d}/q_{h}.png").convert("RGB")).astype(np.float32); n = im.shape[1] // W
    c = np.stack([[im[s * H:(s + 1) * H, t * W:(t + 1) * W] for t in range(n)] for s in range(3)])
    bg = np.median(c.reshape(-1, H, W, 3), 0)
    for s in range(3):
        # the moment with the most drawing in it (edges), not the one with the largest area of flat warning colour
        k = [detail(c[s, t]) for t in range(n)]; t = int(np.argmax(k)); cells.append((h, "右键 Q 大招".split()[s], c[s, t]))
random.Random(seed).shuffle(cells); cols = 6 if len(cells) <= 24 else 9; g = 8; f = ImageFont.truetype(fp, 30)
sheet = Image.new("L", (cols * (W + g) + g, (len(cells) + cols - 1) // cols * (H + g) + g), 235); dr = ImageDraw.Draw(sheet); key = []
for i, (h, s, c) in enumerate(cells):
    y = c @ np.array([.30, .59, .11]); y = np.clip((y / 255) ** .85 * 255 * 1.1, 0, 255).astype(np.uint8); p = (g + i % cols * (W + g), g + i // cols * (H + g))
    sheet.paste(Image.fromarray(y), p); dr.rectangle((p[0], p[1], p[0] + 46, p[1] + 40), fill=20); dr.text((p[0] + 6, p[1] - 2), str(i + 1), font=f, fill=255); key.append(f"{i + 1}\t{h}\t{s}")
sheet.save(out, quality=90); open(out.rsplit(".", 1)[0] + ".txt", "w").write("\n".join(key))
