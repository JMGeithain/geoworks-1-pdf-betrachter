#!/usr/bin/env python3
"""tools/help_de.txt -> out/help_*.bin: text and formatting runs for the
real help window (a GenTextDisplay in a dialog, built like the help of
"Nacht der Amateure", AMATEUR.GEO, GeoWorks 1.2). Taken over from GeoZeit.

Format as found in AMATEUR.GEO:
  char attribute array: header (count, 0x3C, 0), 18-byte elements:
      reference count, 0, font ID, point size (WBFixed: frac, int),
      style, colour index, 0x60, 6 x 0
  char runs:  header (array chunk, 0, 0, 0, 0), pairs (position, element
              offset in the array), end (0x8000, 0)
  para attribute array: copied (tools/help_para_elems.hex); its elements
      carry their own IDs: 0x0D heading, 0x0F text, 0x11 short line,
      0x12 bullet with hanging indent, 0x13 title
  para runs:  like the char runs, with the IDs
Input lines (help_de.txt): "H " heading, "T " text, "B " bullet, "C "
continuation of a bullet, "S " highlighted line, empty = paragraph end.
The text object wraps the lines itself."""
import os, struct, sys
here = os.path.dirname(os.path.abspath(__file__))
root = os.path.join(here, '..')
CHUNK_CEL, CHUNK_PEL = int(sys.argv[1], 16), int(sys.argv[2], 16)
LANG = sys.argv[3] if len(sys.argv) > 3 else 'de'   # de or en (help_en.txt)

BERKELEY = 0x0202
BLACK, BLUE = 0, 1
# element offsets in the char array (6 + 18 * index)
E_BODY, E_TITLE, E_HEAD, E_HIGH = 0x60, 0x2a, 0x3c, 0x4e
elems = [  # (offset, size, colour)
    (0x06, 12, BLACK), (0x18, 12, BLACK), (0x2a, 18, BLUE), (0x3c, 14, BLUE),
    (0x4e, 12, BLUE), (0x60, 12, BLACK), (0x72, 12, BLACK)]
P_TITLE, P_HEAD, P_TEXT, P_SHORT, P_BULLET = 0x13, 0x0d, 0x0f, 0x11, 0x12

paras = [(P_TITLE, E_TITLE, 'PDF Viewer – Help' if LANG == 'en' else 'PDF-Betrachter – Hilfe')]
cur = None
def flush():
    global cur
    if cur: paras.append(cur)
    cur = None
for line in open(os.path.join(here, 'help_%s.txt' % LANG), encoding='utf-8'):
    line = line.rstrip('\n')
    if line.startswith('#'): continue
    if not line.strip():
        flush(); continue
    k, t = line[0], line[2:].strip()
    if k == 'H':
        flush(); paras.append((P_HEAD, E_HEAD, t))
    elif k == 'S':
        flush(); paras.append((P_SHORT, E_HIGH, t))
    elif k == 'B':
        flush(); cur = (P_BULLET, E_BODY, '•\t' + t)
    elif k in 'CT':
        if cur and (k == 'C' or cur[0] == P_TEXT):
            cur = (cur[0], cur[1], cur[2] + ' ' + t)
        else:
            flush(); cur = (P_TEXT, E_BODY, t)
flush()

text = b''
crun, prun = [], []
refc = {}
for pid, ce, t in paras:
    pos = len(text)
    prun.append((pos, pid))
    if not crun or crun[-1][1] != ce:
        crun.append((pos, ce)); refc[ce] = refc.get(ce, 0) + 1
    text += t.encode('mac_roman') + b'\r'
text = text[:-1] + b'\0'

def runs(chunk, lst):
    return struct.pack('<5H', chunk, 0, 0, 0, 0) + b''.join(struct.pack('<HH', p, k) for p, k in lst) + struct.pack('<HH', 0x8000, 0)

cel = struct.pack('<3H', len(elems), 0x3c, 0)
for off, size, col in elems:
    cel += struct.pack('<HHHBHBBB6x', max(refc.get(off, 0), 1), 0, BERKELEY, 0, size, 0, col, 0x60)
assert len(cel) == 6 + 18 * len(elems)
pel = bytes.fromhex(open(os.path.join(here, 'help_para_elems.hex')).read().strip())

os.makedirs(os.path.join(root, 'out'), exist_ok=True)
for name, data in (('txt', text), ('crun', runs(CHUNK_CEL, crun)), ('cel', cel),
                   ('prun', runs(CHUNK_PEL, prun)), ('pel', pel)):
    open(os.path.join(root, 'out', 'help_%s.bin' % name), 'wb').write(data)
print('Hilfe: %d Zeichen, %d Absätze' % (len(text), len(paras)))
