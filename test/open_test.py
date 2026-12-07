# open_sel with a stand-in for the file selector (path, name) and the kernel
from emu import Geos, DG
from unicorn.x86_const import *
g = Geos('/tmp')
orig = g.hook; log = []
def hook(mu, o):
    R = g.reg
    if o == 150: g.setreg(UC_X86_REG_BX, 0x2340); g.cf(False); return
    if o == 169:
        ax, cx, dx, si = R(UC_X86_REG_AX), R(UC_X86_REG_CX), R(UC_X86_REG_DX), R(UC_X86_REG_SI)
        log.append((hex(ax), hex(si), hex(cx), hex(dx)))
        if ax == 0x4202: g.wr(cx, dx, b'\\GEOWORKS\\DOCUMENT\\PDF\0'.ljust(104, b'\0')); g.setreg(UC_X86_REG_BP, 0x0123)
        if ax == 0x4206: g.wr(cx, dx, b'C_DRIVE\0')
        if ax == 0x4200:
            g.setreg(UC_X86_REG_BP, 0x0000)
            if cx: g.wr(cx, dx, b'AUTOGUTH.PDF'.ljust(36, b'\0'))
        g.cf(False); return
    if o == 51: log.append(('setpath', hex(R(UC_X86_REG_BX)), g.cstr(R(UC_X86_REG_DS), R(UC_X86_REG_DX)))); g.cf(False); return
    if o == 52: log.append(('open', g.cstr(R(UC_X86_REG_DS), R(UC_X86_REG_DX)))); g.setreg(UC_X86_REG_AX, 2); g.cf(True); return
    orig(mu, o)
g.hook = hook
lseg = 0x6000; g.wr(lseg, 0, bytes(4096))
g.setv(0xD0, lseg); g.setv(0x9C if False else 0xA0, 1)
import re
for k, v in (('V_INIT', 1),):
    pass
# V_INIT address from the source
src = open('../app/pdfview.nasm', encoding='latin1').read()
addr = lambda n: int(re.search(r'%%define %s\s+(0x[0-9A-Fa-f]+)' % n, src).group(1), 16)
g.setv(addr('V_INIT'), 1); g.setv(addr('V_LSEG'), lseg); g.setv(addr('V_FILE'), 0)
try:
    g.call('open_sel', far=True, cx=5, dx=0, bp=0x2000)    # from the selector: opened file
except Exception as e: print('stop:', e)
for l in log: print(l)
log.clear()
g.call('open_sel', far=True, cx=0x2340, dx=0x9a, bp=0)    # the Öffnen button
for l in log: print(l)
