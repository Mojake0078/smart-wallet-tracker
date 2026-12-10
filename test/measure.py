"""Measure a phone screen in an image the same way for the reference and for
our render: screen rect, vertical bands (height + gap), and colours."""
import sys
from PIL import Image


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def find_screen(px, W, H, x0, x1, dark):
    """Longest run of uniform background per row -> screen bounds."""
    runs = {}
    for y in range(H):
        best = None
        start = None
        for x in range(x0, x1):
            c = px[x, y]
            ok = (lum(c) < 45) if dark else (lum(c) > 232 and max(c) - min(c) < 12)
            if ok:
                if start is None:
                    start = x
            else:
                if start is not None:
                    if best is None or (x - start) > (best[1] - best[0]):
                        best = (start, x - 1)
                    start = None
        if start is not None and (best is None or (x1 - start) > (best[1] - best[0])):
            best = (start, x1 - 1)
        if best and best[1] - best[0] > 200:
            runs[y] = best
    ys = sorted(runs)
    if not ys:
        return None
    xs0 = sorted(r[0] for r in runs.values())[len(runs) // 2]
    xs1 = sorted(r[1] for r in runs.values())[len(runs) // 2]
    return (xs0, ys[0], xs1, ys[-1])


def bands(px, rect, dark, min_rows=2):
    x0, y0, x1, y1 = rect
    bg = px[(x0 + x1) // 2, y0 + 3]
    content = []
    for y in range(y0, y1 + 1):
        n = 0
        for x in range(x0 + 2, x1 - 1):
            c = px[x, y]
            if abs(c[0] - bg[0]) + abs(c[1] - bg[1]) + abs(c[2] - bg[2]) > 30:
                n += 1
        content.append(n)
    out = []
    y = 0
    while y < len(content):
        if content[y] > 3:
            start = y
            gap = 0
            end = y
            while y < len(content) and gap < 3:
                if content[y] > 3:
                    end = y
                    gap = 0
                else:
                    gap += 1
                y += 1
            if end - start >= min_rows:
                out.append((y0 + start, y0 + end))
        else:
            y += 1
    return out, bg


def sample(px, x, y):
    return px[x, y]


def report(path, dark, xr):
    im = Image.open(path).convert('RGB')
    px = im.load()
    W, H = im.size
    rect = find_screen(px, W, H, xr[0], xr[1], dark)
    print('== %s  size=%dx%d' % (path.split('/')[-1], W, H))
    if not rect:
        print('   screen not found')
        return
    sw = rect[2] - rect[0] + 1
    sh = rect[3] - rect[1] + 1
    print('   screen rect=%s  w=%d h=%d ratio=%.2f' % (rect, sw, sh, sh / sw))
    bs, bg = bands(px, rect, dark)
    print('   bg colour = #%02X%02X%02X' % bg)
    prev_end = None
    for i, (a, b) in enumerate(bs):
        gap = '' if prev_end is None else ' gap_before=%d' % (a - prev_end - 1)
        print('   band %2d  y=%4d..%4d  h=%3d (%.1f%% of width)%s'
              % (i, a, b, b - a + 1, (b - a + 1) * 100.0 / sw, gap))
        prev_end = b
    return rect, sw, sh


if __name__ == '__main__':
    ref = '/downloads/image-2be625e3.jpg'
    im = Image.open(ref)
    W, H = im.size
    print('reference size', W, H)
    report(ref, True, (150, 700))
    report(ref, False, (760, 1300))
