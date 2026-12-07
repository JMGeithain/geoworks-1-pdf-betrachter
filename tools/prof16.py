# 8086 profile of PDFCORE in unicorn: estimated 8086 cycles per function.
# Usage: sh tools/prof16.sh [file.pdf [scale256]]  (builds build/prof/core.exe
# from build/pdfcore_w.c with -Dstatic= so that every function is in the map)
# Env: BLK=_func,... hottest blocks of these; CALLS=_func,... call counts.
import sys, struct, re, bisect, collections
from unicorn import *
from unicorn.x86_const import *
import os
D=os.environ.get('PROFDIR','build/prof')
exe=open(D+'/core.exe','rb').read()
hdr=struct.unpack('<14H',exe[:28]); hsz=hdr[4]*16; nrel=hdr[3]; reloff=hdr[12]
img=bytearray(exe[hsz:]); LOAD=0x1000
for i in range(nrel):
    o,s=struct.unpack('<HH',exe[reloff+4*i:reloff+4*i+4]); p=s*16+o
    v=struct.unpack('<H',img[p:p+2])[0]+LOAD; img[p:p+2]=struct.pack('<H',v&0xffff)
syms=[]
for l in open(D+'/core.map'):
    m=re.match(r'([0-9a-f]{4}):([0-9a-f]{4})[+*]?\s+(\S+)',l)
    if m: syms.append(((int(m.group(1),16)+LOAD)*16+int(m.group(2),16),m.group(3)))
syms.sort(); saddr=[a for a,_ in syms]
def sym(a):
    i=bisect.bisect_right(saddr,a)-1; return syms[i][1] if i>=0 else '?'
def faddr(n): return [a for a,s in syms if s==n][0]
mu=Uc(UC_ARCH_X86,UC_MODE_16); mu.mem_map(0,0x110000); mu.mem_write(LOAD*16,bytes(img))
pdf=open(sys.argv[1],'rb').read(); scale=int(sys.argv[2]) if len(sys.argv)>2 else 270
WS,XS,DS,ES,SS=0x3000,0x4000,0x5000,0x6000,0x8000
STUB,STOP=0xF0000,0xF0010
mu.mem_write(STUB,b'\xcb'); mu.mem_write(STOP,b'\xf4')
reads=[0,0]
def rdhook(uc,addr,size,ud):
    sp=uc.reg_read(UC_X86_REG_SP); ss=uc.reg_read(UC_X86_REG_SS)
    a=uc.mem_read(ss*16+sp+4,12); f,off,bo,bs,ln=struct.unpack('<HiHHH',a)
    data=pdf[off:off+ln] if 0<=off<len(pdf) else b''
    uc.mem_write(bs*16+bo,data); uc.reg_write(UC_X86_REG_AX,len(data)); reads[0]+=1; reads[1]+=len(data)
mu.hook_add(UC_HOOK_CODE,rdhook,begin=STUB,end=STUB)
cnt=collections.Counter(); bcnt=collections.Counter(); icache={}
import capstone
cs=capstone.Cs(capstone.CS_ARCH_X86,capstone.CS_MODE_16)
def icost(i):
    m=i.mnemonic; mem='[' in i.op_str
    if m in('mul',): return 120 if 'word' in i.op_str or ',' not in i.op_str and not i.op_str.endswith('l') and not i.op_str.endswith('h') else 75
    if m=='imul': return 135
    if m=='div': return 150
    if m=='idiv': return 170
    if m.startswith('call'): return 25
    if m.startswith('ret'): return 22
    if m.startswith('j') or m.startswith('loop'): return 12
    if m in ('push','pop'): return 13 if not mem else 25
    if m.startswith('rep') : return 40
    if m in('shl','shr','sar','rcl','rcr','rol','ror','sal') and 'cl' in i.op_str: return 24
    return 3+(14 if mem else 0)
def blk(uc,addr,size,ud):
    c=icache.get(addr)
    if c is None:
        code=bytes(uc.mem_read(addr,size)); c=sum(icost(i) for i in cs.disasm(code,addr)); icache[addr]=c
    cnt[sym(addr)]+=c; bcnt[addr]+=c
prof=False
def call(name,args):
    sp=0xFF00; data=b''.join(struct.pack('<H',a&0xffff) for a in args)
    data=struct.pack('<HH',0x0010,0xF000)+data; sp-=len(data)
    mu.mem_write(SS*16+sp,data)
    a=faddr(name); mu.reg_write(UC_X86_REG_CS,a>>4&0xF000 if False else LOAD+((a-LOAD*16)>>4&0xF000))
    for r,v in ((UC_X86_REG_SS,SS),(UC_X86_REG_SP,sp),(UC_X86_REG_DS,0x7000),(UC_X86_REG_ES,0x7000)): mu.reg_write(r,v)
    mu.emu_start(a, STOP)
    return mu.reg_read(UC_X86_REG_AX)
mu.hook_add(UC_HOOK_BLOCK,blk)
calln=collections.Counter()
def chook(uc,addr,size,ud): calln[sym(addr)]+=1
for fn in os.environ.get('CALLS','').split(','):
    if fn: a=faddr(fn); mu.hook_add(UC_HOOK_CODE,chook,begin=a,end=a)
fs=len(pdf)
e=call('_pdf_open',[0,fs&0xffff,fs>>16,0,0xF000,0,WS,64000,0,XS,40000])
print('open',hex(e),'bytes-ish',sum(cnt.values()),'reads',reads); cnt.clear(); reads[:]=[0,0]
# ext pointer table at 0x7000:0
mu.mem_write(0x70000,struct.pack('<HH',0,ES))
call('_pdf_set_ext',[0,WS,0,0x7000,1,58912])
e=call('_pdf_render',[0,WS,0,scale|0x8000,48,DS,58912,0x100,0x7000])
tot=sum(cnt.values())
print('calls',dict(calln)); print('render ret',e,'est. 8086 cycles %.1fM'%(tot/1e6),'reads',reads)
for n,c in cnt.most_common(30): print('%-22s %10d %5.1f%%'%(n,c,100*c/tot))

import os
for fn in os.environ.get('BLK','').split(','):
    if not fn: continue
    print('== blocks of',fn)
    for a,c in sorted(((a,c) for a,c in bcnt.items() if sym(a)==fn),key=lambda x:-x[1])[:8]:
        code=bytes(mu.mem_read(a,40))
        ins=list(cs.disasm(code,a))[:10]
        print('%6.1fM %05x'%(c/1e6,a-LOAD*16),' ; '.join(i.mnemonic+' '+i.op_str for i in ins))
