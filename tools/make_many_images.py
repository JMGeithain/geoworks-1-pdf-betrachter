#!/usr/bin/env python3
"""Generate testdocs/17_many_images.pdf: 40 image XObjects (8x8 RGB with
SMask, like Word writes them), each placed 4 times = 160 placements.
Regression test for the old MAXXO 16 / MAXJOB 12 limits, which silently
dropped every picture past the first dozen on such a page."""
import zlib, os

NIMG, NPLACE, W, H = 40, 4, 8, 8
objs = {}  # num -> bytes (without obj/endobj wrapper)

def stream(dict_extra, data):
    comp = zlib.compress(data)
    return (b"<< /Length %d /Filter /FlateDecode %s >>\nstream\n" % (len(comp), dict_extra)
            + comp + b"\nendstream")

content = []
for place in range(NIMG * NPLACE):
    img = place % NIMG
    col, row = place % 16, place // 16
    x, y = 36 + col * 34, 792 - 60 - row * 34
    content.append(b"q 24 0 0 24 %d %d cm /Im%d Do Q" % (x, y, img))
content = b"\n".join(content)

xobjects = b" ".join(b"/Im%d %d 0 R" % (i, 10 + 2 * i) for i in range(NIMG))
objs[1] = b"<< /Type /Catalog /Pages 2 0 R >>"
objs[2] = b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>"
objs[3] = (b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] "
           b"/Resources << /XObject << " + xobjects + b" >> >> /Contents 4 0 R >>")
objs[4] = stream(b"", content)
for i in range(NIMG):
    rgb = bytes([(i * 37) % 256, (i * 91) % 256, (i * 53) % 256]) * (W * H)
    alpha = bytes([255] * (W * H))
    objs[10 + 2 * i] = stream(
        b"/Type /XObject /Subtype /Image /Width %d /Height %d "
        b"/ColorSpace /DeviceRGB /BitsPerComponent 8 /SMask %d 0 R" % (W, H, 11 + 2 * i), rgb)
    objs[11 + 2 * i] = stream(
        b"/Type /XObject /Subtype /Image /Width %d /Height %d "
        b"/ColorSpace /DeviceGray /BitsPerComponent 8" % (W, H), alpha)

out = bytearray(b"%PDF-1.7\n")
offsets = {}
for num in sorted(objs):
    offsets[num] = len(out)
    out += b"%d 0 obj\n" % num + objs[num] + b"\nendobj\n"
xref = len(out)
size = max(objs) + 1
out += b"xref\n0 %d\n0000000000 65535 f \n" % size
for num in range(1, size):
    out += b"%010d 00000 n \n" % offsets.get(num, 0)
out += b"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (size, xref)

path = os.path.join(os.path.dirname(__file__), "..", "testdocs", "17_many_images.pdf")
open(path, "wb").write(out)
print(path, len(out), "bytes,", NIMG, "images,", NIMG * NPLACE, "placements")
