import glob, os
from fontTools.ttLib import TTFont, TTCollection
from fontTools.pens.boundsPen import BoundsPen

files = []
for d in ("C:/Windows/Fonts", os.path.expanduser("~/AppData/Local/Microsoft/Windows/Fonts")):
    files += glob.glob(os.path.join(d, "*.ttf")) + glob.glob(os.path.join(d, "*.otf")) + glob.glob(os.path.join(d, "*.ttc"))

def probe(font, label):
    try:
        cmap = font.getBestCmap() or {}
    except Exception:
        return
    if 0x20E3 not in cmap:
        return
    gname = cmap[0x20E3]
    gs = font.getGlyphSet()
    try:
        pen = BoundsPen(gs)
        gs[gname].draw(pen)
        bounds = pen.bounds
    except Exception:
        bounds = None
    upem = font["head"].unitsPerEm
    has_ccmp = False
    try:
        gsub = font["GSUB"].table
        for fr in gsub.FeatureList.FeatureRecord:
            if fr.FeatureTag == "ccmp":
                has_ccmp = True
    except Exception:
        pass
    fam = label
    try:
        for rec in font["name"].names:
            if rec.nameID in (1, 4) and rec.platformID == 3:
                fam = rec.toUnicode()
                break
    except Exception:
        pass
    print(f"{label:22s} fam={fam:28s} upem={upem:5d} glyph={gname:12s} bounds={bounds} ccmp={has_ccmp}")

for f in sorted(files):
    try:
        if f.lower().endswith(".ttc"):
            for i, font in enumerate(TTCollection(f, lazy=True).fonts):
                probe(font, f"{os.path.basename(f)}#{i}")
        else:
            probe(TTFont(f, lazy=True, fontNumber=0), os.path.basename(f))
    except Exception:
        pass
