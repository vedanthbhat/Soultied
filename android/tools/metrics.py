# the pixel font's widths at each weight, so text can be laid out without asking the phone
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
import os
R=os.path.dirname(os.path.abspath(__file__)); F=os.environ.get('FONT',R+'/../../public/fonts/PixelifySans-Variable.ttf'); out={}; W=[400,500,600,700]
for w in W:
    f=instantiateVariableFont(TTFont(F),{'wght':w}); h=f['hmtx']; u=f['head'].unitsPerEm; hh=f['hhea']
    for c,g in f.getBestCmap().items(): out.setdefault(c,[]).append(h[g][0])
print(u,hh.ascent,hh.descent,hh.lineGap,len(out),'kern' in f,'GPOS' in f)
f=TTFont(F); hh=f['hhea']
rows=[f'{c}:({a[0]},{a[1]},{a[2]},{a[3]})' for c,a in sorted(out.items())]
open(R+'/../swift/Sources/SwiftUI/FontTable.swift','w').write('// made by android/tools/metrics.py from public/fonts/PixelifySans-Variable.ttf\nenum FontTable {\n    static let em = %d.0, ascent = %d.0, descent = %d.0, gap = %d.0\n    static let raw = "%s"\n    static let widths: [UInt32: (Double, Double, Double, Double)] = {\n        var o: [UInt32: (Double, Double, Double, Double)] = [:]\n        for p in raw.split(separator: ";") { let a = p.split(separator: ","); if a.count == 5, let c = UInt32(a[0]), let x = Double(a[1]), let y = Double(a[2]), let z = Double(a[3]), let w = Double(a[4]) { o[c] = (x, y, z, w) } }\n        return o\n    }()\n}\n'%(f['head'].unitsPerEm,hh.ascent,-hh.descent,hh.lineGap,';'.join(f'{c},{a[0]},{a[1]},{a[2]},{a[3]}' for c,a in sorted(out.items()))))
