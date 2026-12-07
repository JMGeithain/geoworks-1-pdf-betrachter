# draws the dialog "Info ueber PDF-Betrachter" (paint_info) -> info.png
# (preview font DejaVu instead of Berkeley: centring is computed for Berkeley)
from emu import Geos
g = Geos('/tmp', 420, 252)
g.draw_text = True
g.setv(0xF6, 1)
g.call('paint_info', di=0x77)
g.canvas.save('info.png'); print('ok', {k: v for k, v in g.calls.items()})
