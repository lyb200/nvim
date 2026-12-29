import glob, os
from fontTools.ttLib import TTFont, TTCollection

targets = [0x31, 0x20E3, 0xFE0F, 0x2764, 0x1F600]
want = {0x20E3, 0xFE0F}

rows = []
files = []
for d in ("C:/Windows/Fonts", os.path.expanduser("~/AppData/Local/Microsoft/Windows/Fonts")):
    files += glob.glob(os.path.join(d, "*.ttf")) + glob.glob(os.path.join(d, "*.otf")) + glob.glob(os.path.join(d, "*.ttc"))

def scan(font, name):
    try:
        cmap = font.getBestCmap() or {}
    except Exception:
        return None
    hit = [hex(t) for t in targets if t in cmap]
    if 0x20E3 in cmap:
        # width of keycap glyph if available
        w = None
        try:
            hmtx = font["hmtx"]
            gname = cmap[0x20E3]
            w = hmtx[gname][0]
            upem = font["head"].unitsPerEm
            w = round(w / upem, 3)
        except Exception:
            pass
        return (name, hit, w)
    return None

for f in sorted(files):
    try:
        if f.lower().endswith(".ttc"):
            coll = TTCollection(f, lazy=True)
            for i, font in enumerate(coll.fonts):
                r = scan(font, f"{os.path.basename(f)}#{i}")
                if r: rows.append(r)
        else:
            font = TTFont(f, lazy=True, fontNumber=0)
            r = scan(font, os.path.basename(f))
            if r: rows.append(r)
    except Exception as e:
        pass

print("total scanned:", len(files))
for r in rows:
    print(r)
