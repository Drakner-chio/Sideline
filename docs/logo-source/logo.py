"""Draws Sideline's logo: media/icon-400.png (CurseForge) and media/Logo.tga (64 px, in game).

Same family as Syncline, GearShare and Gatherline: rounded square, light blue
edge, dark inside, light blue mark. Sideline's mark: the guide's route with a
detour out to a quest marker and back onto the route.
"""
import os
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, "..", "..", "media")
S = 4                      # draw at 4x, scale down for smooth edges
ACCENT = (79, 195, 247, 255)
DARK = (26, 28, 33, 255)


def bezier(p0, p1, p2, p3, n=200):
    pts = []
    for i in range(n + 1):
        t = i / n
        a, b, c, d = (1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t ** 2, t ** 3
        pts.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0],
                    a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return pts


def stroke(d, pts, width, color):
    r = width / 2
    for x, y in pts:
        d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=color)


def draw(size=400):
    img = Image.new("RGBA", (size * S, size * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([10 * S, 10 * S, 390 * S, 390 * S], radius=72 * S, fill=ACCENT)
    d.rounded_rectangle([33 * S, 33 * S, 367 * S, 367 * S], radius=52 * S, fill=DARK)

    # main route, bottom to top, with an arrow at the top
    x = 138
    stroke(d, [(x, 108 + i) for i in range(0, 210)], 28, ACCENT)
    d.polygon([((x - 36) * S, 122 * S), (x * S, 70 * S), ((x + 36) * S, 122 * S)], fill=ACCENT)
    # start dot
    d.ellipse([(x - 25) * S, (318 - 25) * S, (x + 25) * S, (318 + 25) * S], fill=ACCENT)
    d.ellipse([(x - 10) * S, (318 - 10) * S, (x + 10) * S, (318 + 10) * S], fill=DARK)

    # the detour: leaves the route, out to the quest marker, back onto the route
    cx, cy, r = 262, 208, 60
    out = bezier((x, 286), (x, 250), (cx - 80, cy + 30), (cx - 40, cy + 18))
    back = bezier((cx - 40, cy - 18), (cx - 80, cy - 30), (x, 182), (x, 150))
    stroke(d, out, 26, ACCENT)
    stroke(d, back, 26, ACCENT)

    # quest marker: a circle with an exclamation mark
    d.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=ACCENT)
    d.rounded_rectangle([(cx - 11) * S, (cy - 38) * S, (cx + 11) * S, (cy + 14) * S], radius=10 * S, fill=DARK)
    d.ellipse([(cx - 12) * S, (cy + 22) * S, (cx + 12) * S, (cy + 46) * S], fill=DARK)

    return img.resize((size, size), Image.LANCZOS)


if __name__ == "__main__":
    big = draw()
    big.save(os.path.join(MEDIA, "icon-400.png"))
    small = big.resize((64, 64), Image.LANCZOS)
    small.save(os.path.join(MEDIA, "Logo.tga"))
    big.resize((128, 128), Image.LANCZOS).save(os.path.join(HERE, "preview-128.png"))
    print("ok")
