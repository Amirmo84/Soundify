"""Builds the Android adaptive-icon layers from the Soundify logo.

- ic_background.png: the logo's gradient (+ glow) as a full square, no rounded
  corners (Android applies its own mask shape).
- ic_foreground.png: the white glyph, scaled down so it sits inside the
  adaptive icon safe zone (circle of radius 1/3 of the canvas).

Gradient values are copied from assets/logo/logo.svg.
Usage (from the project root, needs Pillow):
  python3 tool/make_launcher_layers.py assets/logo assets/logo/launcher
  dart run flutter_launcher_icons
"""
import sys

from PIL import Image

logo_dir, out_dir = sys.argv[1], sys.argv[2]
N = 1024

# --- background: linearGradient x1=0.1 y1=0 -> x2=0.9 y2=1 (bounding box)
#     + radialGradient glow cx=0.28 cy=0.18 r=0.7, white 25% -> 0% ---
def hex_rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))

stops = [(0.0, hex_rgb('#9A7BFF')), (0.5, hex_rgb('#7C5CFF')), (1.0, hex_rgb('#FF5C8A'))]
dx, dy = 0.8, 1.0
dd = dx * dx + dy * dy

def color_at(x, y):
    t = min(max(((x - 0.1) * dx + y * dy) / dd, 0.0), 1.0)
    for (o0, c0), (o1, c1) in zip(stops, stops[1:]):
        if t <= o1:
            f = (t - o0) / (o1 - o0)
            c = [a + (b - a) * f for a, b in zip(c0, c1)]
            break
    dist = (((x - 0.28) ** 2 + (y - 0.18) ** 2) ** 0.5) / 0.7
    alpha = 0.25 * (1 - min(dist, 1.0))
    return tuple(round(v * (1 - alpha) + 255 * alpha) for v in c)

pixels = [color_at(i / (N - 1), j / (N - 1)) for j in range(N) for i in range(N)]
bg = Image.new('RGB', (N, N))
bg.putdata(pixels)
bg.save(f'{out_dir}/ic_background.png')

# --- foreground: glyph scaled to fit the safe zone, centred ---
SCALE = 0.86  # outermost bar corners end ~0.31 of the canvas from the centre (< 1/3)
glyph = Image.open(f'{logo_dir}/logo_glyph_1024.png').convert('RGBA')
size = round(N * SCALE)
glyph = glyph.resize((size, size), Image.LANCZOS)
fg = Image.new('RGBA', (N, N), (0, 0, 0, 0))
# alpha_composite keeps the bars' 60% opacity (paste with a mask squares it).
fg.alpha_composite(glyph, ((N - size) // 2, (N - size) // 2))
fg.save(f'{out_dir}/ic_foreground.png')
print('ok')
