"""Pixel icons for the PC / phone shell (界面改版 2a). 16x16, shown at x2.
python3 tools/gen_shell_icons.py  ->  art/m3/ui_start.png, ui_bell.png, ui_home.png
Colours are design tokens (docs/design/设计规范.md)."""
from PIL import Image

PAL = {
    ".": (0, 0, 0, 0),
    "a": (0xFF, 0xB5, 0x47, 255),  # amber
    "w": (0xFF, 0xD3, 0x4F, 255),  # warn (highlight)
    "p": (0xFF, 0x4F, 0xA3, 255),  # pink
    "t": (0xED, 0xEB, 0xFF, 255),  # t1
    "s": (0xA8, 0xA3, 0xCC, 255),  # t2
    "c": (0x4F, 0xD8, 0xFF, 255),  # cyan
}

START = [  # the 星火 spark
    "................",
    ".......a........",
    ".......a........",
    "......aaa.......",
    "......awa.......",
    ".....aawaa......",
    ".aaaaawwwaaaaa..",
    "..aawwwwwwwaa...",
    "...aaawwwaaa....",
    "....aawwwaa.....",
    "....aawawaa.....",
    "...aaa...aaa....",
    "...aa.....aa....",
    "..a.........a...",
    "................",
    "................",
]

BELL = [
    "................",
    ".......t........",
    "......ttt.......",
    ".....ttttt......",
    "....ttsssst.....",
    "....tssssst.....",
    "....tssssst.....",
    "....tssssst.....",
    "...ttssssstt....",
    "...tssssssst....",
    "..ttttttttttt...",
    "................",
    "......ttt.......",
    ".......t........",
    "................",
    "................",
]

HOME = [  # phone dock "home" glyph (unused when the home indicator is a bar)
    "................",
    "................",
    ".......c........",
    "......ccc.......",
    ".....ccccc......",
    "....ccccccc.....",
    "...ccccccccc....",
    "....c.....c.....",
    "....c.ccc.c.....",
    "....c.c.c.c.....",
    "....c.c.c.c.....",
    "....ccc.ccc.....",
    "................",
    "................",
    "................",
    "................",
]


def save(rows, path):
    im = Image.new("RGBA", (16, 16))
    for y, r in enumerate(rows):
        assert len(r) == 16, (path, y, len(r))
        for x, ch in enumerate(r):
            im.putpixel((x, y), PAL[ch])
    im.save(path)


if __name__ == "__main__":
    save(START, "art/m3/ui_start.png")
    save(BELL, "art/m3/ui_bell.png")
    save(HOME, "art/m3/ui_home.png")
    print("ok")
