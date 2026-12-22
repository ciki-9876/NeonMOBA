#!/usr/bin/env python3
"""UI fonts of the toy style: Resource Han Rounded CN (资源圆体, SIL OFL 1.1), Bold for text, Heavy for display.
Subset to GB2312 + everything the old body font covered + every character in the game's scripts.
usage: tools/gen_fonts.py <folder with ResourceHanRoundedCN-*.ttf>"""
import glob, os, sys
from fontTools import subset
from fontTools.ttLib import TTFont
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = sys.argv[1]
chars = set(range(0x20, 0x7f)) | set(range(0xa0, 0x100)) | set(range(0x2000, 0x2070)) | set(range(0x2190, 0x2200)) | set(range(0x2460, 0x2474)) | set(range(0x25a0, 0x2700)) | set(range(0x3000, 0x3030)) | set(range(0xff00, 0xffef))
for hi in range(0xb0, 0xf8):
    for lo in range(0xa1, 0xff):
        try: chars.add(ord(bytes([hi, lo]).decode("gb2312")))
        except UnicodeDecodeError: pass
old = os.path.join(HERE, "art/fonts/NotoSansSC-Medium-subset.otf")
if os.path.exists(old): chars |= set(TTFont(old).getBestCmap())
used = set()
for f in glob.glob(HERE + "/**/*.gd", recursive=True):
    used |= set(map(ord, open(f, encoding="utf-8").read()))
chars |= used
for weight, out in [("Medium", "RHRounded-Medium-subset.ttf"), ("Heavy", "RHRounded-Heavy-subset.ttf")]:
    f = TTFont(os.path.join(src, "ResourceHanRoundedCN-%s.ttf" % weight))
    miss = sorted(c for c in used if c > 0x20 and c not in f.getBestCmap())
    o = subset.Options(); o.layout_features = ["kern", "liga"]; o.hinting = False; o.name_IDs = ["*"]; o.notdef_outline = True
    s = subset.Subsetter(o); s.populate(unicodes=chars); s.subset(f)
    p = os.path.join(HERE, "art/fonts", out); f.save(p)
    print(out, os.path.getsize(p) // 1024, "KB; characters in scripts the font lacks:", "".join(map(chr, miss)))
