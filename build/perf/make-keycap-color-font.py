# -*- coding: utf-8 -*-
"""Build a 1-cell COLOR keycap font from Segoe UI Emoji's COLR v0 layers.

Neovim allocates 1 cell for "1️⃣" (0031 FE0F 20E3), while Segoe UI Emoji's
keycap glyph is 2812/2048 = 1.373 em wide (~2.75 cells), so naive fallback
overwrites the next cell. This font rebuilds each keycap within ONE cell
(0.5 em advance, matching AgaveNFMono) by:
  - scaling the black outline + blue face layers uniformly into a 500x500 box;
  - scaling the WHITE DIGIT layer independently to fill ~68% of the box width
    and ~66% of its height (Segoe UI Emoji's digit is only 26% of the face),
    so the numeral stays legible at h18;
  - using GSUB ccmp ligatures to compose (digit, FE0F, 20E3) into one COLR glyph.
"""
import os
import sys

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.basePen import BasePen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont, newTable
from fontTools.otlLib.builder import LigatureSubstBuilder, LookupBuilder, buildLookup
from PIL import Image, ImageDraw

SEGOE = r"C:\Windows\Fonts\seguiemj.ttf"
AGAVE = r"D:\neovim\fonts\AgaveNFMono-Regular.ttf"
OUT = r"D:\neovim\fonts\KeycapColor2.ttf"
PREVIEW_DIR = r"D:\neovim\state\keycap-color"
UPEM = 1000
CELL = 500  # AgaveNFMono advance 1024 @ 2048 upem = 0.5 em

# Character -> (black outline, blue face, white digit) layer glyph names in seguiemj.ttf.
# Source glyph order is not numeric: verified by rasterizing all 12 COLR glyphs.
KEYCAPS = {
    "0": ("glyph07365", "glyph07366", "glyph07367"),
    "1": ("glyph07345", "glyph07346", "glyph07347"),
    "2": ("glyph07361", "glyph07362", "glyph07363"),
    "3": ("glyph07357", "glyph07358", "glyph07359"),
    "4": ("glyph07337", "glyph07338", "glyph07339"),
    "5": ("glyph07333", "glyph07334", "glyph07335"),
    "6": ("glyph07353", "glyph07354", "glyph07355"),
    "7": ("glyph07349", "glyph07350", "glyph07351"),
    "8": ("glyph07329", "glyph07330", "glyph07331"),
    "9": ("glyph07341", "glyph07342", "glyph07343"),
    "#": ("glyph07369", "glyph07370", "glyph07371"),
    "*": ("glyph07325", "glyph07326", "glyph07327"),
}
# CPAL Color stores (blue, green, red, alpha); #000000, #0078D7, #FFFFFF
from fontTools.ttLib.tables.C_P_A_L_ import Color
# Reuse Segoe UI Emoji's exact CPAL table and colorIDs (0=black, 101=#0078D7,
# 1=white) so the colors are byte-identical to the native 🔟 emoji.
COLOR_IDS = (0, 101, 1)
OUTER_BBOX = (256, 2556, -431, 1869)  # 2300 x 2300
BOX = (0, CELL, 80, 80 + CELL)        # x0,x1,y0,y1 in new upem
DIGIT_MAX_W = 400
DIGIT_MAX_H = 400
DIGIT_CX = CELL / 2
DIGIT_CY = 80 + CELL / 2


def bounds(glyph, glyf):
    c, _, _ = glyph.getCoordinates(glyf)
    xs = [p[0] for p in c]
    ys = [p[1] for p in c]
    return min(xs), max(xs), min(ys), max(ys)


def transform_for(src_bbox, dst_bbox):
    x0, x1, y0, y1 = src_bbox
    dx0, dx1, dy0, dy1 = dst_bbox
    sx = (dx1 - dx0) / (x1 - x0)
    sy = (dy1 - dy0) / (y1 - y0)
    s = min(sx, sy)
    tx = dx0 + ((dx1 - dx0) - (x1 - x0) * s) / 2 - x0 * s
    ty = dy0 + ((dy1 - dy0) - (y1 - y0) * s) / 2 - y0 * s
    return (s, 0, 0, s, tx, ty)


def digit_transform(src_bbox):
    x0, x1, y0, y1 = src_bbox
    w, h = x1 - x0, y1 - y0
    s = min(DIGIT_MAX_W / w, DIGIT_MAX_H / h)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    return (s, 0, 0, s, DIGIT_CX - cx * s, DIGIT_CY - cy * s)


class SamplingPen(BasePen):
    """Rasterization helper: samples TrueType quadratic/cubic curves."""

    def __init__(self, gs, scale, ox, oy, draw, color):
        super().__init__(gs)
        self.scale, self.ox, self.oy, self.draw, self.color = scale, ox, oy, draw, color
        self.cur = []

    def _t(self, p):
        return (self.ox + p[0] * self.scale, self.oy - p[1] * self.scale)

    def _moveTo(self, p):
        self.cur = [self._t(p)]

    def _lineTo(self, p):
        self.cur.append(self._t(p))

    def _curveToOne(self, p1, p2, p3):
        a, b, c, d = self.cur[-1], self._t(p1), self._t(p2), self._t(p3)
        for i in range(1, 13):
            t = i / 12
            u = 1 - t
            self.cur.append((
                u**3*a[0] + 3*u*u*t*b[0] + 3*u*t*t*c[0] + t**3*d[0],
                u**3*a[1] + 3*u*u*t*b[1] + 3*u*t*t*c[1] + t**3*d[1],
            ))

    def _qCurveToOne(self, p1, p2):
        a, b, c = self.cur[-1], self._t(p1), self._t(p2)
        for i in range(1, 13):
            t = i / 12
            u = 1 - t
            self.cur.append((
                u*u*a[0] + 2*u*t*b[0] + t*t*c[0],
                u*u*a[1] + 2*u*t*b[1] + t*t*c[1],
            ))

    def _closePath(self):
        if len(self.cur) >= 3:
            self.draw.polygon(self.cur, fill=self.color)
        self.cur = []

    def _endPath(self):
        self.cur = []

    def addComponent(self, glyphName, transform):
        tp = TransformPen(self, transform)
        self.glyphSet[glyphName].draw(tp, self.glyphSet)


class FlattenToPen(BasePen):
    """Forward outlines while expanding composite glyphs of the source font."""

    def __init__(self, gs, target):
        super().__init__(gs)
        self.target = target

    def _moveTo(self, p):
        self.target.moveTo(p)

    def _lineTo(self, p):
        self.target.lineTo(p)

    def _curveToOne(self, p1, p2, p3):
        self.target.curveTo(p1, p2, p3)

    def _qCurveToOne(self, p1, p2):
        self.target.qCurveTo(p1, p2)

    def _closePath(self):
        self.target.closePath()

    def _endPath(self):
        self.target.endPath()

    def addComponent(self, glyphName, transform):
        self.glyphSet[glyphName].draw(TransformPen(self, transform), self.glyphSet)


def layer_pen(gs, glyph_name, matrix):
    pen = TTGlyphPen(None)
    tp = TransformPen(pen, matrix)
    gs[glyph_name].draw(FlattenToPen(gs, tp), gs)
    return pen.glyph()


def render_preview(src_font, layers_by_char, matrices):
    gs = src_font["glyf"]
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    W, H, S = 140, 180, 0.20
    img = Image.new("RGB", (W * 4, H * 3), (30, 30, 30))
    d = ImageDraw.Draw(img)
    src_pal = src_font["CPAL"].palettes[0]
    for idx, ch in enumerate(KEYCAPS):
        cx, cy = (idx % 4) * W, (idx // 4) * H
        for li, (gname, cid) in enumerate(zip(layers_by_char[ch], COLOR_IDS)):
            col = src_pal[cid]
            pen = SamplingPen(gs, S, cx + 20, cy + 120, d, (col.red, col.green, col.blue))
            gs[gname].draw(TransformPen(pen, matrices[ch][li]), gs)
        d.text((cx + 6, cy + 6), ch, fill=(255, 255, 0))
    p = os.path.join(PREVIEW_DIR, "planned-1cell.png")
    img.save(p)
    print("preview saved:", p)
    return p


def main(mode="preview"):
    src = TTFont(SEGOE, lazy=False)
    ag = TTFont(AGAVE, lazy=False)
    sgs = src["glyf"]
    ag_cmap = ag.getBestCmap()
    ag_gs = ag.getGlyphSet()
    ag_upem = ag["head"].unitsPerEm
    ag_scale = UPEM / ag_upem

    box_tf = transform_for(OUTER_BBOX, BOX)
    plain_codepoints = [0x30 + i for i in range(10)] + [0x23, 0x2A]
    char_by_cp = {cp: chr(cp) for cp in plain_codepoints}
    char_by_cp[0x23] = "#"
    char_by_cp[0x2A] = "*"

    layers_by_char = {}
    matrices = {}
    glyph_order = []
    cmap = {0x20: "space"}
    glyf = {}
    hmtx = {}
    color_layers = {}

    def add_empty(name, adv):
        glyph_order.append(name)
        pen = TTGlyphPen(None)
        glyf[name] = pen.glyph()
        hmtx[name] = (adv, 0)

    add_empty(".notdef", CELL)
    add_empty("space", CELL)

    for cp, ch in char_by_cp.items():
        gname = ag_cmap[cp]
        tpen = TTGlyphPen(None)
        ag_gs[gname].draw(TransformPen(tpen, (ag_scale, 0, 0, ag_scale, 0, 0)))
        newname = "u%04X" % cp
        glyph_order.append(newname)
        cmap[cp] = newname
        glyf[newname] = tpen.glyph()
        hmtx[newname] = (round(ag["hmtx"][gname][0] * ag_scale), 0)

    for cp, name in ((0xFE0F, "uniFE0F"), (0x20E3, "uni20E3")):
        glyph_order.append(name)
        cmap[cp] = name
        pen = TTGlyphPen(None)
        glyf[name] = pen.glyph()
        hmtx[name] = (0, 0)

    for ch, (black, blue, white) in KEYCAPS.items():
        wb = bounds(sgs[white], sgs)
        dtf = digit_transform(wb)
        tf_list = (box_tf, box_tf, dtf)
        matrices[ch] = tf_list
        layers_by_char[ch] = (black, blue, white)
        kname = "kc_" + ("num" if ch == "#" else "star" if ch == "*" else ch)
        glyph_order.append(kname)
        glyf[kname] = layer_pen(sgs, black, box_tf)
        hmtx[kname] = (CELL, 0)
        layer_names = [kname + "_b", kname + "_f", kname + "_d"]
        color_layers[kname] = []
        for li, (src_g, dst_g) in enumerate(zip((black, blue, white), layer_names)):
            glyph_order.append(dst_g)
            glyf[dst_g] = layer_pen(sgs, src_g, tf_list[li])
            hmtx[dst_g] = (0, 0)
            color_layers[kname].append((dst_g, COLOR_IDS[li]))

    render_preview(src, layers_by_char, matrices)
    if mode == "preview":
        return

    fb = FontBuilder(UPEM, isTTF=True)
    fb.setupGlyphOrder(glyph_order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyf)
    fb.setupHorizontalMetrics(hmtx)
    fb.setupHorizontalHeader(ascent=800, descent=-200)
    fb.setupNameTable({
        "familyName": "KeycapColor2",
        "styleName": "Regular",
        "uniqueFontIdentifier": "KeycapColor2 Regular 1.0",
        "fullName": "KeycapColor2 Regular",
        "psName": "KeycapColor2-Regular",
        "version": "Version 1.0",
    })
    fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, usWinAscent=800,
                usWinDescent=200, usWeightClass=400, usWidthClass=5)
    fb.setupPost()
    font = fb.font

    colr = newTable("COLR")
    colr.version = 0
    from fontTools.ttLib.tables.C_O_L_R_ import LayerRecord
    colr.ColorLayers = {
        k: [LayerRecord(name=gn, colorID=ci) for gn, ci in v]
        for k, v in color_layers.items()
    }
    font["COLR"] = colr

    from copy import deepcopy
    font["CPAL"] = deepcopy(src["CPAL"])

    from fontTools.ttLib.tables import otTables
    rules = {}
    for cp, ch in char_by_cp.items():
        base = "u%04X" % cp
        kname = "kc_" + ("num" if ch == "#" else "star" if ch == "*" else ch)
        rules.setdefault(base, []).append((["uniFE0F", "uni20E3"], kname))
        rules[base].append((["uni20E3"], kname))
    ligsub = otTables.LigatureSubst()
    ligsub.Format = 1
    ligsub.Coverage = otTables.Coverage()
    ligsub.Coverage.glyphs = sorted(rules.keys(), key=glyph_order.index)
    ligsub.ligatures = {}
    for base in ligsub.Coverage.glyphs:
        entries = []
        for comps, target in rules[base]:
            lig = otTables.Ligature()
            lig.Component = comps
            lig.LigGlyph = target
            entries.append(lig)
        ligsub.ligatures[base] = entries
    lookup = otTables.Lookup()
    lookup.LookupType = 4
    lookup.LookupFlag = 0
    lookup.SubTable = [ligsub]

    gsub = newTable("GSUB")
    gsub.table = otTables.GSUB()
    gsub.table.Version = 0x00010000
    script = otTables.Script()
    script.ScriptTag = "DFLT"
    dls = otTables.DefaultLangSys()
    dls.LookupOrder = None
    dls.ReqFeatureIndex = 0xFFFF
    dls.FeatureIndex = [0]
    script.DefaultLangSys = dls
    script.LangSysRecord = []
    gsub.table.ScriptList = otTables.ScriptList()
    srec = otTables.ScriptRecord()
    srec.ScriptTag = "DFLT"
    srec.Script = script
    gsub.table.ScriptList.ScriptRecord = [srec]
    feat = otTables.Feature()
    feat.FeatureTag = "ccmp"
    feat.FeatureParams = None
    feat.LookupListIndex = [0]
    frec = otTables.FeatureRecord()
    frec.FeatureTag = "ccmp"
    frec.Feature = feat
    gsub.table.FeatureList = otTables.FeatureList()
    gsub.table.FeatureList.FeatureRecord = [frec]
    gsub.table.LookupList = otTables.LookupList()
    gsub.table.LookupList.Lookup = [lookup]
    font["GSUB"] = gsub

    font.save(OUT)
    print("saved font:", OUT, "glyphs", len(glyph_order))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "preview")
