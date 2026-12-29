# Sprite pipeline

Every sprite is a small 3D model written as code and rendered with Blender, used as a
Python module (`bpy`). The PNGs in `app/assets/sprites/` are committed, so building the app needs
none of this.

```
python3.13 -m venv .venv && .venv/bin/pip install bpy==5.3.1 pillow numpy   # once, ~400 MB
.venv/bin/python tools/sprites/build.py                    # everything: about 15 minutes on 4 cores
.venv/bin/python tools/sprites/build.py crop_corn decor_   # only names with these prefixes
SAMPLES=20 .venv/bin/python tools/sprites/build.py --out /tmp/draft crop_corn      # quick draft
.venv/bin/python tools/sprites/sheet.py /tmp/draft /tmp/sheet.png                  # contact sheet
node tools/sprites/check-art.mjs app/assets/sprites        # names, sizes, transparency
```

Then look at the game itself: `SCREENSHOT_DIR=/some/dir flutter test test/scene_test.dart` (in `app/`)
writes the farm, the shop and the login screen.

- `kit.py`: camera, light, cartoon material and ink lines. `shapes.py`: the tile canvas and the leaf material.
- `ground.py`, `crops.py`, `animals.py`, `scenery.py`, `icons.py`: the sprites, each with its own
  `SPRITES` table; `models.py` joins them.
- The look is defined in `docs/ART_BIBLE.md`. Read it before changing a sprite.

## Conventions (the Flutter side relies on them)

- The camera is orthographic, 30 degrees above the ground, which gives exactly 2:1 tiles.
- Plots, pens, crops and animals share a **128x128 canvas** whose tile diamond is centred at
  (64, 88), half-size 62x31. Layers are drawn at the same rect, so they stack without offsets.
- Other sprites have their own canvas and ground point. They are listed twice, in `SPRITES` and in
  `_decorSizes` in `app/lib/src/iso.dart`: change both.
- Rendered at 4x, light from the upper left, shadows to the right.
- Crops have four stages: `crop_<id>_0..2` while growing and `_3` when ripe; `bubble_<id>` is the
  harvest bubble over the field, `item_<id>` the same goods without a bubble, for the shop and the time card.
- `decor_sails` is separate from `decor_windmill` because the game turns it.
- `decor_cow` and `decor_chicken` are the pen animals with a full shadow, for the login screen.
- `ground_grass` is a seamless texture and has no transparency.
- Adding a sprite: write a function in its family file, add it to `SPRITES` there, to `Sprites.names` in
  `app/lib/src/sprites.dart` (a test decodes every name) and to `check-art.mjs`.
- Adding a crop or animal also needs the server catalog entry.

Originality: nothing here is traced or copied from any other game.
