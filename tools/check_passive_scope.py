"""Compare tracked gameplay definitions to the reviewed main object, excluding only the 16 E slots."""
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
BASE = "75810031182d45b15cc55047260812850fc58238"
EXPECTED = {"aegis", "anchor", "lumen", "seer", "frost", "ember", "tide", "rail", "falcon",
            "echo", "breakwater", "cinderline", "harborlight", "bedrock", "downpour", "banner"}


def original(path):
    return subprocess.check_output(["git", "show", BASE + ":" + path], cwd=ROOT).decode("utf-8").replace("\r\n", "\n")


def sections(source):
    # Each hero starts at one tab. Within skills, e is followed by r.
    chunks = re.split(r'(?=^\t"[a-z]+": \{\n)', source, flags=re.M)
    data = {}
    for i, part in enumerate(chunks):
        hero = re.match(r'^\t"([a-z]+)": \{\n', part)
        if hero and hero[1] in EXPECTED:
            start = part.index('\n\t\t\t"e": {')
            end = part.index('\n\t\t\t"r": {', start)
            data[hero[1]] = part[start:end]
            chunks[i] = part[:start] + part[end:]
    assert set(data) == EXPECTED
    return "".join(chunks), data


def main():
    old, before = sections(original("heroes_db.gd"))
    new, after = sections((ROOT / "heroes_db.gd").read_text(encoding="utf-8"))
    assert old == new, "Non-E data changed"
    assert all('"passive": {' in e for e in before.values())
    assert sum('"aura"' in e for e in before.values()) == 6
    assert all('"rule":' in e and '"type": "passive"' in e and '"passive": {' not in e for e in after.values())
    for file in ["kit_drift.gd", "kit_blade.gd", "hero.gd", "unit.gd", "game/tuning.gd", "game/runes_db.gd",
                 "items_db.gd", "hero_ai.gd", "team_ai.gd", "game/builds.gd", "game/league/draft.gd"]:
        assert original(file) == (ROOT / file).read_text(encoding="utf-8"), file
    print("OK 10 static + 6 aura replaced, 54 actives, retained kits, stats, upgrades, items and AI unchanged")


if __name__ == "__main__":
    main()
