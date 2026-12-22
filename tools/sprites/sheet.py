"""Contact sheet on grass, layered as in the game:  python sheet.py DIR OUT.png [cell-px]"""
import os
import sys

from PIL import Image, ImageDraw

d, out, cell = sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 256
names = sorted(f[:-4] for f in os.listdir(d) if f.endswith('.png'))
cols = min(6, len(names))
sheet = Image.new('RGBA', (cols * cell, -(-len(names) // cols) * cell), '#7fbf3f')
for i, n in enumerate(names):
    base = 'soil_wet' if n.startswith('crop_') else 'pen' if n.startswith('animal_') else None
    for layer in ([base] if base in names else []) + [n]:
        im = Image.open(os.path.join(d, layer + '.png')).convert('RGBA')
        im.thumbnail((cell, cell), Image.LANCZOS)
        x, y = i % cols * cell, i // cols * cell
        sheet.alpha_composite(im, (x + (cell - im.width) // 2, y + (cell - im.height) // 2))
    ImageDraw.Draw(sheet).text((i % cols * cell + 4, i // cols * cell + 2), n, fill='white')
sheet.convert('RGB').save(out)
