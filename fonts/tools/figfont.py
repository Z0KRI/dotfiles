#!/usr/bin/env python3
# Agrega iconos de SF Symbols a fonts/sf-symbols.ttf desde un archivo .fig de
# Figma (el de la comunidad "SF Symbols"), sin tocar los glifos que ya están.
#
# Por qué: la fuente es un subconjunto hecho de los SVG de SF Symbols. Sin una
# Mac para abrir la app de SF Symbols, no es fácil sacar más SVG. Pero el .fig
# de Figma trae los 2459 símbolos como vectores; este script los lee directo.
#
# Uso:
#   python3 figfont.py SF_Symbols_Community.fig ../sf-symbols.ttf manifest.json
#
# manifest.json: lista de { "cp": "E96E", "sf": "airplane", "key": "airplaneMode" }
#   cp  = codepoint nuevo (en el Área de Uso Privado, a partir de E96E)
#   sf  = nombre exacto del símbolo en SF Symbols (= nombre del frame en el .fig)
#   key = cómo lo llamarás en Theme.qml (solo informativo; Theme se edita aparte)
#
# Qué hace: por cada entrada que NO exista ya en la fuente, saca su vector del
# .fig, lo escala igual que los demás (ver AJUSTE) y lo mete en la fuente.
#
# El AJUSTE (escala y posición) se dedujo comparando los iconos que están en
# la fuente Y en el .fig: una sola escala global clava el tamaño con ~3 % de
# error. Fontello (que hizo la fuente original) recorta cada glifo y lo alinea
# a la izquierda con margen 8; aquí se replica eso.

import sys, json, struct, zipfile, zlib

# ── AJUSTE fig(28) -> unidades de fuente (upem 1000) ──────────────────────
S   = 49.563     # escala global
TY  = 1175.33    # desplazamiento vertical (con volteo de Y)
LSB = 8.0        # margen izquierdo fijo, como en la fuente original

# ── lector kiwi ───────────────────────────────────────────────────────────
class R:
    def __init__(s, d): s.d=d; s.i=0
    def byte(s): b=s.d[s.i]; s.i+=1; return b
    def vu(s):
        v=0; sh=0
        while True:
            b=s.byte(); v|=(b&127)<<sh; sh+=7
            if not (b&128) or sh>=35: break
        return v & 0xFFFFFFFF
    def vi(s):
        v=s.vu(); return (~(v>>1)) if (v&1) else (v>>1)
    def vul(s):
        v=0; sh=0
        while True:
            b=s.byte(); v|=(b&127)<<sh; sh+=7
            if not (b&128) or sh>=70: break
        return v
    def vl(s):
        v=s.vul(); return (~(v>>1)) if (v&1) else (v>>1)
    def vf(s):
        f=s.byte()
        if f==0: return 0.0
        bits=f|(s.byte()<<8)|(s.byte()<<16)|(s.byte()<<24)
        bits=((bits<<23)|(bits>>9))&0xFFFFFFFF
        return struct.unpack('<f',struct.pack('<I',bits))[0]
    def st(s):
        o=bytearray()
        while True:
            b=s.byte()
            if b==0: break
            o.append(b)
        return o.decode('utf-8','replace')

def parse_schema(data):
    r=R(data); n=r.vu(); defs=[]
    for _ in range(n):
        name=r.st(); kind=r.byte(); fc=r.vu(); fields=[]
        for _ in range(fc):
            fn=r.st(); ft=r.vi(); arr=r.byte()!=0; val=r.vu()
            fields.append((fn,ft,arr,val))
        defs.append((name,kind,fields))
    return defs

def load_fig(path):
    with zipfile.ZipFile(path) as z:
        raw=z.read('canvas.fig')
    off=8; struct.unpack_from('<I',raw,off)[0]; off+=4
    chunks=[]
    while off<len(raw):
        ln=struct.unpack_from('<I',raw,off)[0]; off+=4
        chunks.append(zlib.decompress(raw[off:off+ln],-15)); off+=ln
    defs=parse_schema(chunks[0])
    byname={d[0]:i for i,d in enumerate(defs)}
    fbid={i:{f[3]:f for f in d[2]} for i,d in enumerate(defs) if d[1]==2}
    NC=byname['NodeChange']
    KEEP={'guid','parentIndex','type','name','size','transform','fillGeometry'}
    def one(r,t):
        if t<0:
            if t==-1: return r.byte()!=0
            if t==-2: return r.byte()
            if t==-3: return r.vi()
            if t==-4: return r.vu()
            if t==-5: return r.vf()
            if t==-6: return r.st()
            if t==-7: return r.vl()
            return r.vul()
        name,kind,fields=defs[t]
        if kind==0: return r.vu()
        if kind==1:
            return {f[0]:field(r,f) for f in fields}
        o={}
        while True:
            fid=r.vu()
            if fid==0: break
            f=fbid[t][fid]; v=field(r,f)
            if t!=NC or f[0] in KEEP: o[f[0]]=v
        return o
    def field(r,f):
        if f[2]:
            return [one(r,f[1]) for _ in range(r.vu())]
        return one(r,f[1])
    doc=one(R(chunks[1]), byname['Message'])
    return doc

# ── extraer un símbolo del documento ──────────────────────────────────────
ARGC={1:2,2:2,3:4,4:6,0:0}
def gk(g): return (g.get('sessionID'),g.get('localID')) if g else None
def matmul(a,b):
    return (a[0]*b[0]+a[1]*b[3],a[0]*b[1]+a[1]*b[4],a[0]*b[2]+a[1]*b[5]+a[2],
            a[3]*b[0]+a[4]*b[3],a[3]*b[1]+a[4]*b[4],a[3]*b[2]+a[4]*b[5]+a[5])
def mat_of(nc):
    t=nc.get('transform')
    return (t['m00'],t['m01'],t['m02'],t['m10'],t['m11'],t['m12']) if t else (1,0,0,0,1,0)

class Fig:
    def __init__(s, doc):
        s.blobs=doc['blobs']
        s.children={}
        for nc in doc['nodeChanges']:
            pi=nc.get('parentIndex')
            if pi: s.children.setdefault(gk(pi.get('guid')),[]).append(nc)
        s.frames={}
        for nc in doc['nodeChanges']:
            if nc.get('type')==4 and abs((nc.get('size') or {}).get('x',0)-28)<0.01 and nc.get('name'):
                s.frames.setdefault(nc['name'],nc)
    def commands(s, name):
        fr=s.frames.get(name)
        if not fr: return None
        out=[]
        def walk(node,acc):
            for ch in s.children.get(gk(node['guid']),[]):
                m=matmul(acc,mat_of(ch))
                if ch.get('type') in (5,6,7,8,9,10,11):
                    for p in (ch.get('fillGeometry') or []):
                        blob=bytes(s.blobs[p['commandsBlob']]['bytes']); off=0
                        for _ in range(10**9):
                            if off>=len(blob): break
                            t=blob[off]; off+=1; na=ARGC[t]
                            f=struct.unpack_from('<%df'%na,blob,off); off+=4*na
                            nf=[]
                            for j in range(0,len(f),2):
                                nf+= [m[0]*f[j]+m[1]*f[j+1]+m[2], m[3]*f[j]+m[4]*f[j+1]+m[5]]
                            out.append((t,tuple(nf)))
                walk(ch,m)
        walk(fr,(1,0,0,0,1,0))
        return out

def bbox(cmds):
    xs=[];ys=[]
    for t,f in cmds:
        for j in range(0,len(f),2): xs.append(f[j]); ys.append(f[j+1])
    return (min(xs),min(ys),max(xs),max(ys))

# ── construir el glifo y meterlo en la fuente ─────────────────────────────
def add_glyphs(fig, ttf_path, manifest):
    from fontTools.ttLib import TTFont
    from fontTools.pens.ttGlyphPen import TTGlyphPen
    from fontTools.pens.cu2quPen import Cu2QuPen
    font=TTFont(ttf_path); glyf=font['glyf']; hmtx=font['hmtx']; order=font.getGlyphOrder()
    present={cp for tb in font['cmap'].tables if tb.isUnicode() for cp in tb.cmap}
    added=[]
    for e in manifest:
        cp=int(e['cp'],16); sf=e['sf']
        if cp in present:
            print('ya existe U+%04X, lo salto'%cp); continue
        cmds=fig.commands(sf)
        if not cmds:
            print('NO está en el .fig:', sf); continue
        fb=bbox(cmds); tx=LSB-S*fb[0]
        def TX(x,y): return (x*S+tx, -y*S+TY)
        tp=TTGlyphPen(None); pen=Cu2QuPen(tp,1.0); opened=False
        for t,f in cmds:
            if t==1:
                if opened: pen.closePath()
                pen.moveTo(TX(f[0],f[1])); opened=True
            elif t==2: pen.lineTo(TX(f[0],f[1]))
            elif t==3: pen.qCurveTo(TX(f[0],f[1]),TX(f[2],f[3]))
            elif t==4: pen.curveTo(TX(f[0],f[1]),TX(f[2],f[3]),TX(f[4],f[5]))
            elif t==0:
                if opened: pen.closePath(); opened=False
        if opened: pen.closePath()
        gname='u%04X'%cp
        glyf[gname]=tp.glyph()
        hmtx[gname]=(round(S*(fb[2]-fb[0])+2*LSB), round(LSB))
        if gname not in order: order.append(gname)
        for tb in font['cmap'].tables:
            if tb.isUnicode(): tb.cmap[cp]=gname
        added.append((cp,sf))
        print('añadido U+%04X %s'%(cp,sf))
    font.setGlyphOrder(order); font['maxp'].numGlyphs=len(order)
    font.save(ttf_path)
    print('guardado', ttf_path, '(%d añadidos)'%len(added))

if __name__=='__main__':
    if len(sys.argv)<4:
        print(__doc__); sys.exit(1)
    figpath, ttfpath, manpath = sys.argv[1], sys.argv[2], sys.argv[3]
    print('leyendo', figpath, '…')
    fig=Fig(load_fig(figpath))
    manifest=json.load(open(manpath))
    add_glyphs(fig, ttfpath, manifest)
