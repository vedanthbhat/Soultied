#!/usr/bin/env python3
"""Turns what Look drew (swift/Sources/Look) into pictures, playing the same list of commands Stage.kt plays on the phone.
   look.py <folder> [names…]   (needs skia-python)"""
import sys, os, struct, json, glob
import numpy as np, skia
D=sys.argv[1]; HERE=os.path.dirname(os.path.abspath(__file__)); K=float(os.environ.get('SCALE','2'))
FACES={}
def face(w):     # (skia for Python can't turn the font's weight up, so each weight is made into a font of its own)
    w=min(700,max(400,round(w/100)*100))
    if w not in FACES:
        t=f'/tmp/pixelify-{w}.ttf'
        if not os.path.exists(t):
            from fontTools.ttLib import TTFont; from fontTools.varLib.instancer import instantiateVariableFont
            instantiateVariableFont(TTFont(os.environ.get('FONT',HERE+'/../../public/fonts/PixelifySans-Variable.ttf')),{'wght':w}).save(t)
        FACES[w]=skia.Typeface.MakeFromFile(t)
    return FACES[w]
FALL=[skia.Typeface('DejaVu Sans'),skia.Typeface('Noto Color Emoji')]
texts={}; b=open(D+'/texts.bin','rb').read(); i=0
while i<len(b): k,n=struct.unpack_from('<ii',b,i); texts[k]=b[i+8:i+8+n].decode('utf8'); i+=8+n
pics={}
def pic(i):
    if i not in pics:
        b=open(f'{D}/p{i}.bin','rb').read(); w,h=struct.unpack_from('<ii',b); pics[i]=skia.Image.fromarray(np.frombuffer(b,np.uint8,offset=8).reshape(h,w,4).copy(),skia.kRGBA_8888_ColorType)
    return pics[i]
def play(name):
    raw=open(f'{D}/{name}.list','rb').read(); W=np.frombuffer(raw,np.uint32); F=np.frombuffer(raw,np.float32); p=0
    ctl=json.loads(open(f'{D}/{name}.controls').read() or '[]') if os.path.exists(f'{D}/{name}.controls') else []
    size=[int(v) for v in os.environ.get('SIZE','393x852').split('x')]; S=skia.Surface(int(size[0]*K),int(size[1]*K)); c=S.getCanvas(); c.clear(skia.ColorBLACK); c.scale(K,K); ops=0
    def u():
        nonlocal p; p+=1; return int(W[p-1])
    def f():
        nonlocal p; p+=1; return float(F[p-1])
    def rect(): return skia.Rect(f(),f(),f(),f())
    def path():
        q=skia.Path()
        for _ in range(u()):
            k=u()
            if k==0: q.moveTo(f(),f())
            elif k==1: q.lineTo(f(),f())
            elif k==2: q.quadTo(f(),f(),f(),f())
            elif k==3: q.cubicTo(f(),f(),f(),f(),f(),f())
            else: q.close()
        return q
    def stops():
        n=u(); C,L=[],[]
        for _ in range(n): C.append(u()); L.append(f())
        if n==1: C,L=C*2,[0,1]
        return C,L
    def paint():
        a=skia.Paint(AntiAlias=True); k=u()
        if k==0: a.setColor(u())
        elif k==1: g=[f() for _ in range(4)]; C,L=stops(); a.setShader(skia.GradientShader.MakeLinear([(g[0],g[1]),(g[2],g[3])],C,L))
        else: g=[f() for _ in range(3)]; C,L=stops(); a.setShader(skia.GradientShader.MakeRadial((g[0],g[1]),g[2],C,L))
        return a
    while p<len(W):
        o=u(); ops+=1
        if o==1: c.save(); c.translate(f(),f())
        elif o==2: c.restore()
        elif o==3: c.save()
        elif o==4: x,y,a,b=f(),f(),f(),f(); c.translate(a,b); c.scale(x,y); c.translate(-a,-b)
        elif o==5: d,a,b=f(),f(),f(); c.rotate(d,a,b)
        elif o==6: r=rect(); c.clipRect(r,True)
        elif o==7: c.clipPath(path(),True)
        elif o==8: u(); a=f(); r=rect(); c.saveLayerAlpha(r,int(max(0,min(1,a))*255))
        elif o==9: r=rect(); a=paint(); c.drawRect(r,a)
        elif o==10: e=u(); q=path(); q.setFillType(skia.PathFillType.kEvenOdd if e else skia.PathFillType.kWinding); c.drawPath(q,paint())
        elif o==11:
            w,cap,join,n=f(),u(),u(),u(); dash=[f() for _ in range(n)]; ph=f(); q=path(); a=paint(); a.setStyle(skia.Paint.kStroke_Style); a.setStrokeWidth(w); a.setStrokeCap([skia.Paint.kButt_Cap,skia.Paint.kRound_Cap,skia.Paint.kSquare_Cap][cap]); a.setStrokeJoin([skia.Paint.kMiter_Join,skia.Paint.kRound_Join,skia.Paint.kBevel_Join][join])
            if n: dash=dash*2 if n%2 else dash; a.setPathEffect(skia.DashPathEffect.Make(dash,ph))
            c.drawPath(q,a)
        elif o==12:
            i=struct.unpack('<i',struct.pack('<I',u()))[0]; r=rect(); s=u(); t=u(); al=f(); a=skia.Paint(AntiAlias=False); a.setAlphaf(max(0,min(1,al)))
            if t: a.setColorFilter(skia.ColorFilters.Blend(t,skia.BlendMode.kSrcIn))
            c.drawImageRect(pic(i),r,skia.SamplingOptions(skia.FilterMode.kLinear if s else skia.FilterMode.kNearest),a)
        elif o==13:
            t=texts[u()]; x,y,z,w=f(),f(),f(),u(); col=u(); kern=f(); sl=u(); fn=skia.Font(face(w),z); fn.setSubpixel(True); fn.setHinting(skia.FontHinting.kNone); fn.setLinearMetrics(True); fn.setSkewX(-.2 if sl else 0); a=skia.Paint(AntiAlias=True); a.setColor(col)
            for ch in t:
                g=fn
                if ch not in ' \n' and fn.unicharToGlyph(ord(ch))==0:
                    for q in FALL:
                        if q.unicharToGlyph(ord(ch)): g=skia.Font(q,z*.9); break
                c.drawString(ch,x,y,g,a); x+=g.measureText(ch)+kern
        elif o==14: u(); r=f(); b=rect(); a=skia.Paint(); a.setImageFilter(skia.ImageFilters.Blur(max(r,.01),max(r,.01))); c.saveLayer(b,a)
        elif o==15: u(); r,x,y,cc=f(),f(),f(),u(); b=rect(); a=skia.Paint(); a.setImageFilter(skia.ImageFilters.DropShadow(x,y,r*.6,r*.6,cc)); c.saveLayer(b,a)
        elif o==16: m=[f() for _ in range(20)]; b=rect(); a=skia.Paint(); a.setColorFilter(skia.ColorFilters.Matrix(m)); c.saveLayer(b,a)
        elif o==17: b=rect(); c.saveLayer(b,None)
        elif o==18: b=rect(); a=skia.Paint(); a.setBlendMode(skia.BlendMode.kDstIn); c.saveLayer(b,a)
        elif o==19: r=rect(); c.drawRect(r,skia.Paint(Color=0xFF10182E))
        elif o==20:
            q=[rect() for _ in range(u())]; a=skia.Paint(AntiAlias=False); a.setColor(u())
            for r in q: c.drawRect(r,a)
        else: raise SystemExit(f'{name}: op {o} at {p}')
    for q in ctl:      # where the phone's own boxes go
        a=skia.Paint(AntiAlias=True,Color=0xFF3388FF if q['kind']=='web' else 0x8033AA55,Style=skia.Paint.kStroke_Style); c.drawRect(skia.Rect.MakeXYWH(q['x'],q['y'],q['w'],q['h']),a)
        t=q.get('text') or q.get('hint') or q['kind']; c.drawString(t[:60],q['x']+2,q['y']+float(q.get('size',12))*.95,skia.Font(face(int(q.get('weight',400))),float(q.get('size',12))),skia.Paint(AntiAlias=True,Color=int(q['color'] if q.get('text') else q.get('hintColor','4278190080'))))
    S.makeImageSnapshot().save(f'{D}/{name}.png',skia.kPNG); return ops
for n in sys.argv[2:] or [os.path.basename(x)[:-5] for x in sorted(glob.glob(D+'/*.list'))]: print(n,play(n),'ops')
