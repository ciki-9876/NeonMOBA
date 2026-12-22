#!/usr/bin/env python3
"""base room layers: keep only the pixels of base_<room><n>.png that differ from base_spark.png.  art_layers.py <dir>"""
import sys, glob, os
from PIL import Image, ImageChops, ImageFilter
d = sys.argv[1]
b = Image.open(f"{d}/base_spark.png").convert("RGB")
for f in glob.glob(f"{d}/base_*[123].png"):
    im = Image.open(f)
    if im.mode == "RGBA":
        continue
    r, g, bl = ImageChops.difference(im.convert("RGB"), b).split()
    m = ImageChops.lighter(ImageChops.lighter(r, g), bl).point(lambda v: 255 if v > 5 else 0)
    m = m.filter(ImageFilter.MedianFilter(3)).filter(ImageFilter.MaxFilter(3))
    out = im.convert("RGBA"); out.putalpha(m); out.save(f)
