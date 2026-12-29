"""What several sprite families share: the tile canvas and the leaf material."""
import math

from kit import mat

TAU = 2 * math.pi

# Canvas, ground point and render size of everything that stands on a tile.
TILE = ((128, 128), (64, 88), (512, 512))


def m_leaf(low='#2f8a2b', high='#8fd440', rib='#c9ec7c', coat=0.25):
    """Leaves run from a cool deep green to a warm yellow green."""
    return mat(low, high, rough=0.42, coat=coat, rib=rib, noise=0.10, scale=1.4)
