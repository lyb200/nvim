"""Build KeycapBlank v2: digits/#/* (outlines copied from AgaveNFMono) + zero-width marks.

Cluster "1️⃣" (1 + VS16 + U+20E3) is shaped in a single font by DirectWrite; if that font
lacks the digit, the digit vanishes. So this font must carry the digit outline, plus
empty zero-advance glyphs for U+FE0F and U+20E3 -> digit shows, keycap box does not.
"""
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

SRC = r"D:\neovim\fonts\AgaveNFMono-Regular.ttf"
UPEM = 1000

src = TTFont(SRC, lazy=False)
src_upem = src["head"].unitsPerEm
src_cmap = src.getBestCmap()
src_glyphset = src.getGlyphSet()
src_hmtx = src["hmtx"]

scale = UPEM / src_upem

digits = {0x30 + i: chr(0x30 + i) for i in range(10)}
extra = {0x23: "numbersign", 0x2A: "asterisk"}

glyph_order = [".notdef", "space"]
cmap = {0x20: "space"}
glyf = {}
hmtx = {}

# .notdef / space empty
pen = TTGlyphPen(None)
glyf[".notdef"] = pen.glyph()
hmtx[".notdef"] = (600, 0)
pen = TTGlyphPen(None)
glyf["space"] = pen.glyph()
hmtx["space"] = (600, 0)

for cp, ch in list(digits.items()) + list(extra.items()):
    if cp not in src_cmap:
        continue
    gname = src_cmap[cp]
    tpen = TTGlyphPen(None)
    ttpen = TransformPen(tpen, (scale, 0, 0, scale, 0, 0))
    src_glyphset[gname].draw(ttpen)
    newname = "u%04X" % cp
    glyph_order.append(newname)
    cmap[cp] = newname
    glyf[newname] = tpen.glyph()
    adv = src_hmtx[gname][0]
    hmtx[newname] = (int(round(adv * scale)), 0)

for cp, newname in ((0xFE0F, "uniFE0F"), (0x20E3, "uni20E3")):
    glyph_order.append(newname)
    cmap[cp] = newname
    pen = TTGlyphPen(None)
    glyf[newname] = pen.glyph()
    hmtx[newname] = (0, 0)

fb = FontBuilder(UPEM, isTTF=True)
fb.setupGlyphOrder(glyph_order)
fb.setupCharacterMap(cmap)
fb.setupGlyf(glyf)
fb.setupHorizontalMetrics(hmtx)
fb.setupHorizontalHeader(ascent=800, descent=-200)
fb.setupNameTable({
    "familyName": "KeycapBlank2",
    "styleName": "Regular",
    "uniqueFontIdentifier": "KeycapBlank2 Regular 2.0",
    "fullName": "KeycapBlank2 Regular",
    "psName": "KeycapBlank2-Regular",
    "version": "Version 2.0",
})
fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, usWinAscent=800, usWinDescent=200,
            usWeightClass=400, usWidthClass=5)
fb.setupPost()
out = r"D:\neovim\fonts\KeycapBlank2.ttf"
fb.save(out)
print("saved", out, "| source upem", src_upem, "| glyphs", len(glyph_order))

