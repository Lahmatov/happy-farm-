"""All sprites: name -> (builder, canvas size, ground anchor, output pixels).

Each builder makes one small 3D model in an empty scene. Original designs, nothing traced or copied.
Scenery canvases are wide enough for the whole shadow (check-art.mjs fails if one is cut off)."""
import animals
import crops
import ground
import icons
import scenery

SPRITES = {**ground.SPRITES, **crops.SPRITES, **animals.SPRITES, **scenery.SPRITES, **icons.SPRITES}
