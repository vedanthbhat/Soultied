"""Redraws the letters of Pixelify Sans that people misread, in its own style, at both ends of the weight axis (400 and
700):

  5   was the same drawing as its S
  2   read as an 8 or an S ("$29.99" as "$89.99" on the payment screen)
  7   read as a 1 ("1 days free")
  C   curled round almost shut and read as an O or a G ("Oozy")
  fi  the font joined f and i into something like an A ("Are" for "fire"): now they stay two letters

The builds run it before anything's made (native-ios.yml, pages.yml). Running it again changes nothing:

  python3 scripts/pixel-five.py public/fonts/PixelifySans-Variable.ttf public/fonts/PixelifySans-Variable.ttf
"""
import sys
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import Glyph, GlyphCoordinates
from fontTools.ttLib.tables.ttProgram import Program
from fontTools.ttLib.tables.TupleVariation import TupleVariation

# each drawing is its strokes: (left, bottom, right, top) at the lightest weight, then the same stroke at the heaviest
# (outer edges stay on the font's grid; edges facing a counter move into it, as the rest of the font does)
DRAWINGS = {
    'five': [
        ((60, 530, 525, 631), (61, 501, 542, 638)),
        ((60, 350, 161, 540), (61, 331, 188, 510)),
        ((60, 350, 433, 450), (61, 331, 453, 467)),
        ((423, 78, 525, 350), (414, 74, 542, 341)),
        ((151, -12, 433, 88), (149, -11, 453, 125)),
        ((60, 78, 161, 179), (61, 74, 188, 211)),
    ],
    'two': [
        ((151, 530, 433, 631), (149, 501, 453, 638)),
        ((60, 440, 161, 540), (61, 420, 188, 547)),
        ((423, 350, 525, 540), (414, 331, 542, 547)),
        ((242, 260, 433, 359), (230, 250, 453, 380)),
        ((151, 169, 252, 270), (140, 155, 276, 290)),
        ((60, 78, 161, 179), (61, 74, 188, 205)),
        ((60, -12, 525, 88), (61, -11, 542, 125)),
    ],
    'seven': [
        ((60, 530, 525, 631), (61, 501, 542, 638)),
        ((423, 440, 525, 540), (414, 420, 542, 510)),
        ((333, 260, 433, 450), (318, 250, 446, 450)),
        ((242, -12, 343, 270), (226, -11, 354, 275)),
    ],
    'C': [
        ((151, 530, 525, 631), (149, 501, 542, 638)),
        ((60, 78, 161, 540), (61, 74, 188, 547)),
        ((151, -12, 525, 88), (149, -11, 542, 125)),
    ],
}

src, out = sys.argv[1], sys.argv[2]
t = TTFont(src)
glyf = t['glyf']


def corners(b):
    x0, y0, x1, y1 = b
    return [(x0, y0), (x0, y1), (x1, y1), (x1, y0)]


for name, strokes in DRAWINGS.items():
    # (how the width changes with the weight is the old drawing's last four points: kept)
    old = t['gvar'].variations[name]
    assert len(old) == 1 and old[0].axes == {'wght': (0.0, 1.0, 1.0)}
    phantom = [p or (0, 0) for p in old[0].coordinates[-4:]]
    light = [p for a, _ in strokes for p in corners(a)]
    heavy = [p for _, b in strokes for p in corners(b)]
    g = Glyph()
    g.numberOfContours = len(strokes)
    g.coordinates = GlyphCoordinates(light)
    g.endPtsOfContours = [4 * i + 3 for i in range(len(strokes))]
    # on the outline, and (the first) that the strokes overlap, so nothing's cut out where they do
    g.flags = bytearray([1 | 0x40] + [1] * (len(light) - 1))
    g.program = Program()
    g.program.fromBytecode(b'')
    glyf[name] = g
    g.recalcBounds(glyf)
    # its width stays; the left side bearing is where the drawing starts
    t['hmtx'][name] = (t['hmtx'][name][0], g.xMin)
    deltas = [(b[0] - a[0], b[1] - a[1]) for a, b in zip(light, heavy)] + list(phantom)
    t['gvar'].variations[name] = [TupleVariation({'wght': (0.0, 1.0, 1.0)}, deltas)]

# no joined letters: f and i stay apart
gsub = t['GSUB'].table
joined = {i for i, r in enumerate(gsub.FeatureList.FeatureRecord) if r.FeatureTag == 'liga'}
for s in gsub.ScriptList.ScriptRecord:
    for ls in [s.Script.DefaultLangSys] + [r.LangSys for r in s.Script.LangSysRecord]:
        if ls:
            ls.FeatureIndex = [i for i in ls.FeatureIndex if i not in joined]
            ls.FeatureCount = len(ls.FeatureIndex)

# say so in the version string (the licence lets a modified font keep the name; it asks that changes be clear)
for rec in t['name'].names:
    if rec.nameID == 5:
        said = str(rec).split('; Soultied:')[0]
        rec.string = said + '; Soultied: 2, 5, 7 and C redrawn, fi kept apart'
t.save(out)
print('redrawn:', ', '.join(DRAWINGS), out)
