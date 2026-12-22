"""Renders sprites:  python build.py [--out DIR] [name-prefix ...]   (see README.md)"""
import argparse
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
import models  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument('--out', default=os.path.join(os.path.dirname(__file__), '../../app/assets/sprites'))
ap.add_argument('prefix', nargs='*')
args = ap.parse_args()
out = os.path.abspath(args.out)
os.makedirs(out, exist_ok=True)
names = [n for n in models.SPRITES if not args.prefix or any(n.startswith(p) for p in args.prefix)]
for i, name in enumerate(names):
    build, canvas, anchor, px = models.SPRITES[name]
    t = time.time()
    kit.reset(seed=sum(map(ord, name)))
    build()
    kit.render(os.path.join(out, name + '.png'), canvas, anchor, px)
    print(f'[{i + 1}/{len(names)}] {name} {time.time() - t:.1f}s', flush=True)
