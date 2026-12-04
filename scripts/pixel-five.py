"""Redraws Pixelify Sans's 5, which was the same drawing as its S: now a flat, square-cornered top, a straight stem
down the left, the middle bar and the bowl, at both ends of the weight axis (400 and 700). Run once on the font
(running it again changes nothing):

  python3 scripts/pixel-five.py public/fonts/PixelifySans-Variable.ttf public/fonts/PixelifySans-Variable.ttf
"""
import sys
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import Glyph, GlyphCoordinates
from fontTools.ttLib.tables.ttProgram import Program
from fontTools.ttLib.tables.TupleVariation import TupleVariation

REG = [(151, -12), (151, 78), (60, 78), (60, 179), (161, 179), (161, 88), (423, 88), (423, 350), (60, 350), (60, 631),
       (525, 631), (525, 530), (161, 530), (161, 450), (433, 450), (433, 350), (525, 350), (525, 78), (433, 78), (433, -12)]
# the same points at the heaviest weight, by the font's own rule for each value (outer edges stay on the grid, edges
# facing a counter move into it)
X = {60: 61, 151: 149, 161: 188, 423: 414, 433: 453, 525: 542}
Y = {-12: -11, 78: 74, 88: 125, 179: 211, 350: 331, 450: 467, 530: 501, 631: 638}
BOLD = [(X[x], Y[y]) for x, y in REG]

src, out = sys.argv[1], sys.argv[2]
t = TTFont(src)
# (the old drawing's variations first, while the glyph they number points in is still there)
old = t['gvar'].variations['five']
assert len(old) == 1 and old[0].axes == {'wght': (0.0, 1.0, 1.0)}
phantom = old[0].coordinates[-4:]
g = Glyph()
g.numberOfContours = 1
g.coordinates = GlyphCoordinates(REG)
g.endPtsOfContours = [len(REG) - 1]
g.flags = bytearray([1] * len(REG))
g.program = Program()
g.program.fromBytecode(b'')
glyf = t['glyf']
glyf['five'] = g
g.recalcBounds(glyf)
# keep its width; the left side bearing is where the drawing starts
adv, _ = t['hmtx']['five']
t['hmtx']['five'] = (adv, g.xMin)
deltas = [(b[0] - r[0], b[1] - r[1]) for r, b in zip(REG, BOLD)] + list(phantom)
t['gvar'].variations['five'] = [TupleVariation({'wght': (0.0, 1.0, 1.0)}, deltas)]
# say so in the version string (the licence lets a modified font keep the name; it asks that changes be clear)
for rec in t['name'].names:
    if rec.nameID == 5 and 'Soultied' not in str(rec):
        rec.string = str(rec) + '; Soultied: the 5 redrawn'
t.save(out)
print('five redrawn:', out)
