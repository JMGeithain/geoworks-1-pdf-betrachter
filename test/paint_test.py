# paint of a page in the scrolling view (stand-ins for the view messages)
import re, sys
from emu import Geos
from unicorn.x86_const import *
src=open('../app/pdfview.nasm',encoding='latin1').read()
defs=dict(re.findall(r'^%define\s+(\w+)\s+([^;\n]+)',src,re.M))
def ev(n):
    e=re.sub(r'[A-Za-z_]\w*',lambda m: str(ev(m.group(0))) if m.group(0) in defs else m.group(0),defs[n].strip())
    return eval(e)
W,H,OX,OY=700,500,int(sys.argv[2]),int(sys.argv[3])
g=Geos('/tmp',W,H); orig=g.hook; log=[]
def hook(mu,o):
    R=g.reg
    if o==150: g.setreg(UC_X86_REG_BX,0x2340); g.cf(False); return
    if o==356: g.mask=R(UC_X86_REG_AX)&0xff; g.cf(False); return
    if o==169: log.append((hex(R(UC_X86_REG_AX)),hex(R(UC_X86_REG_SI)),R(UC_X86_REG_CX),R(UC_X86_REG_DX))); g.cf(False); return
    if o==440:
        g.setreg(UC_X86_REG_AX,OX); g.setreg(UC_X86_REG_BX,OY); g.setreg(UC_X86_REG_CX,OX+W-1); g.setreg(UC_X86_REG_DX,OY+H-1); g.cf(False); return
    if o==336 and getattr(g,'mask',25)==57:   # 50 % pattern
        x0,y0,x1,y1=[R(r) for r in (UC_X86_REG_AX,UC_X86_REG_BX,UC_X86_REG_CX,UC_X86_REG_DX)]
        for y in range(max(0,y0),min(H,y1)):
            for x in range(max(0,x0)+(y&1),min(W,x1),2): g.canvas.putpixel((x,y),(0,0,0))
        g.cf(False); return
    orig(mu,o)
g.hook=hook
base=sys.argv[1]
dl=open(base+'-0.dl','rb').read()[4:]
dseg=0x7000; g.wr(dseg,0,bytes(64000)); g.wr(dseg,48,dl)
lseg=0x6000; g.wr(lseg,0,bytes(ev('L_SIZE'))); g.wr(lseg,ev('L_FULL'),b'\\GEOWORKS\\GUTHANS1.PDF\0')
for n,v in (('V_DSEG',dseg),('V_LSEG',lseg),('V_INIT',1),('V_MODE',0),('V_NPAGES',1),('V_PAGE',0),('V_ZOOM',270),('V_PW',int(sys.argv[4])),('V_PH',int(sys.argv[5])),('V_ERR',0)):
    g.setv(ev(n),v)
g.draw_text=True
g.call('get_bounds',di=0x77); g.call('paint',di=0x77)
g.canvas.save('paint.png'); print(log); print('status:',g.cstr(lseg,ev('L_MSG2')))
