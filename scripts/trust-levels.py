"""Trust Fall's levels, built from layers, bottom to top: each is a platform row with the row just above it (where
you stand: coins, pop-up spikes, critters) and the one above that (head height: hidden blocks), so every step up is
three rows. Writes src/games/trustLevels.ts and the iPhone's TrustLevels.swift (the same levels):

  python3 scripts/trust-levels.py && npx tsx scripts/trust-check.ts

'#' ground  'X' bricks  '?' coin block  '=' ledge  '^' spikes  'S' spring  'c' coin  'g' critter  'D' the door
the unfair ones: 'f' a fake ledge (air)  'v' a ledge that drops away  'h' a hidden block (there only from below,
until it's found)  'i' an invisible ledge (there all the same)  'p' spikes that pop up as you pass  'F' a fake door
"""
import json

W = 12
E = '.' * W
L = []


def level(name, line, layers, door, top_door):
    """layers: (platform, above, mid), bottom to top; door: the door's platform; top_door: the row the door
    (and any fake one) stands in, used for both its rows"""
    rows = []
    stack = [('#' * W, '....A..B....', E)] + [(l[0], l[1] if len(l) > 1 and l[1] else E, l[2] if len(l) > 2 and l[2] else E) for l in layers] + [(door, top_door, top_door)]
    for plat, above, mid in reversed(stack):
        rows += [mid, above, plat]
    rows = [E] + rows
    for i, r in enumerate(rows):
        assert len(r) == W, (name, i, r, len(r))
    L.append(dict(name=name, line=line, movers=[], rows=rows))


level('Trust me', 'Only one of you can see the traps. Seer: talk your person up, and tap a tile to warn them.', [
    ('.==......==.',),
    ('...ff====...', '.c........c.'),
    ('====....====',),
    ('...======...', '......p.....'),
    ('.===....===.',),
    ('....=vv=....', '......c.....'),
    ('.====...====',),
    ('....=ff=....',),
], '..######....', '....DD......')

level('Mind your head', 'Some blocks are only there when you jump into them. Ask before you jump.', [
    ('....====....', '.c........c.'),
    ('.====....===', '', '...h......h.'),
    ('......====..', '', '.......h....'),
    ('.====...vvv.',),
    ('.....======.', '', '........h...'),
    ('.=====......', '', '...h........'),
    ('.===...====.', '', '..h.....h...'),
    ('....===.....',),
], '....######..', '......DD....')

level('Knock knock', 'Two doors at the top. One of them is lying.', [
    ('.==......==.',),
    ('...======...', '.....cc.....'),
    ('.===....===.',),
    ('...======...',),
    ('====....vvvv',),
    ('...======...', '.....p......'),
    ('.====..====.',),
    ('....=ffff=..',),
], '####....####', '.FF......DD.')

level('Stepping stones', 'The way up is on blocks nobody can see until they hit their head on one. Seer, count the steps.', [
    ('.===....===.', '..p.........'),
    ('......=====.',),
    ('#########...', '...^^^^^....'),
    ('........====',),
    ('..ff====....',),
    ('.===...===..',),
    ('....h..h....',),
], '.......#####', '.........DD.')

level('Falling floor', 'Every ledge here drops away a moment after you land. Keep moving.', [
    ('.==......==.',),
    ('...vv==vv...',),
    ('.===....vvv.',),
    ('...vvvvvv...',),
    ('vvvv....====',),
    ('....vvvv....',),
    ('.vvvv.......',),
    ('.....vvvv...',),
], '..######....', '....DD......')

level('Spike garden', 'Spikes come up as you walk past. The seer knows where.', [
    ('.==......==.',),
    ('...======...', '.....pp.....'),
    ('.=====.=====', '..p.....p...'),
    ('====...=====', '.........p..'),
    ('...========.', '.....p..p...'),
    ('.====...====', '..p.......p.'),
    ('...======...',),
    ('.====..====.', '.p........p.'),
], '....######..', '......DD....')

level('Nothing is real', 'Half of these ledges are made of nothing. Which half?', [
    ('.ffff..====.',),
    ('.====..ffff.',),
    ('.ffff..====.',),
    ('.====..ffff.',),
    ('.ffff..====.',),
    ('.====..ffff.',),
    ('.ffff..====.',),
    ('.====..ffff.',),
], '..######....', '....DD......')

level('Easy money', 'Coins on every ledge. Some of them are worth it.', [
    ('.==......==.', '....c..c....'),
    ('.==.ffff.==.', '....cccc....'),
    ('....====....',),
    ('.===....fff.', '.c........c.'),
    ('....vvvv....', '....cccc....'),
    ('.fff....===.', '.cc......cc.'),
    ('..fff..===..', '..ccc..ccc..'),
    ('..====......',),
], '...######...', '.....DD.....')

level('Leap of faith', 'Jump where there’s nothing to land on. There is something. Probably.', [
    ('...======...', '.....p......'),
    ('.===....===.',),
    ('........====',),
    ('##########..', '..^^^^^^^...'),
    ('.....iii....',),
    ('..iii...fff.',),
    ('......iii...',),
    ('...====.....',),
], '######......', '..DD........')

level('The last door', 'Everything at once. Then the door. The real one, hopefully.', [
    ('.===....fff.',),
    ('...======...', '.......p....'),
    ('.vvv....===.',),
    ('....=ff=....',),
    ('.====..====.', '.p........p.'),
    ('.ffff..vvvv.',),
    ('.....iii....',),
    ('.===....===.', '', '.....h......'),
], '####....####', '.DD......FF.')


# ---------- written out for the website and the iPhone ----------

import os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..') + '/'



def num(x):
    return repr(x) if isinstance(x, float) and x != int(x) else str(int(x))


out = ["import type { TrustLevelDef } from './trustFall';", '',
       '/** Trust Fall’s levels (made by a script from the level drawings; see trustFall.ts for the traps) */',
       'export const TRUST_LEVELS: TrustLevelDef[] = [']
for lv in L:
    out.append('  {')
    out.append(f"    name: {json.dumps(lv['name'], ensure_ascii=False)},")
    out.append(f"    line: {json.dumps(lv['line'], ensure_ascii=False)},")
    if lv['movers']:
        out.append('    movers: [')
        for m in lv['movers']:
            out.append('      { ' + ', '.join(f"{k}: {num(m[k])}" for k in ('c', 'r', 'w', 'dx', 'dy', 'period', 'phase')) + ' },')
        out.append('    ],')
    else:
        out.append('    movers: [],')
    out.append('    rows: [')
    for r in lv['rows']:
        out.append(f"      '{r}',")
    out.append('    ],')
    out.append('  },')
out.append('];')
open(R + 'src/games/trustLevels.ts', 'w').write('\n'.join(out) + '\n')


def sn(x):
    return f"{float(x)!r}" if not float(x).is_integer() else f"{int(x)}"


sw = ['import Foundation', '',
      '/* Trust Fall’s levels: the same as the website’s src/games/trustLevels.ts (made by a script from the level drawings) */',
      '', 'extension TrustFall {', '    public static let levelDefs: [LevelDef] = [']
for lv in L:
    sw.append('        LevelDef(')
    sw.append(f"            name: {json.dumps(lv['name'], ensure_ascii=False)},")
    sw.append(f"            line: {json.dumps(lv['line'], ensure_ascii=False)},")
    if lv['movers']:
        sw.append('            movers: [')
        for m in lv['movers']:
            sw.append(f"                Platform.MoverDef(c: {m['c']}, r: {m['r']}, w: {m['w']}, dx: {sn(m['dx'])}, dy: {sn(m['dy'])}, period: {sn(m['period'])}, phase: {sn(m['phase'])}),")
        sw.append('            ],')
    else:
        sw.append('            movers: [],')
    sw.append('            rows: [')
    for r in lv['rows']:
        sw.append(f'                "{r}",')
    sw.append('            ]')
    sw.append('        ),')
sw.append('    ]')
sw.append('}')
open(R + 'native/SoultiedCore/Sources/SoultiedCore/Games/TrustLevels.swift', 'w').write('\n'.join(sw) + '\n')
print('wrote', len(L), 'levels')
