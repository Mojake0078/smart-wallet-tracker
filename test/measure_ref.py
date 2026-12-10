"""Reference-design measurement v2."""
from collections import Counter
from PIL import Image

REF = '/downloads/image-2be625e3.jpg'
LIGHT = (780, 78, 1067, 679)
DARKBG = (11, 19, 21)
DARKX = (275, 563)

im = Image.open(REF).convert('RGB')
px = im.load()
W, H = im.size
x0, y0, x1, y1 = LIGHT
SW = x1 - x0 + 1
SH = y1 - y0 + 1


def patch(x, y, r=1):
    acc = [0, 0, 0]
    n = 0
    for dx in range(-r, r + 1):
        for dy in range(-r, r + 1):
            c = px[x + dx, y + dy]
            for i in range(3):
                acc[i] += c[i]
            n += 1
    return tuple(v // n for v in acc)


def hexs(c):
    return '#%02X%02X%02X' % c


def dist(a, b):
    return abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2])


cnt = Counter()
for yy in range(y0 + 40, y0 + 60):
    for x in range(x0 + 3, x1 - 2):
        cnt[px[x, yy]] += 1
bg = cnt.most_common(1)[0][0]
print('LIGHT screen %dx%d ratio=%.2f  bg=%s' % (SW, SH, SH / float(SW), hexs(bg)))

rows = []
for y in range(y0, y1 + 1):
    n = sum(1 for x in range(x0 + 2, x1 - 1) if dist(px[x, y], bg) > 24)
    rows.append(n)

bands = []
y = 0
while y < len(rows):
    if rows[y] > 2:
        s = y
        g = 0
        e = y
        while y < len(rows) and g < 2:
            if rows[y] > 2:
                e = y
                g = 0
            else:
                g += 1
            y += 1
        bands.append((y0 + s, y0 + e))
    else:
        y += 1

print('\nBANDS  (h, gap in px and as %% of screen width %d)' % SW)
prev = None
for i, (a, b) in enumerate(bands):
    gap = '' if prev is None else ' gap=%2d (%4.1f%%)' % (a - prev - 1, (a - prev - 1) * 100.0 / SW)
    print('  %2d y=%4d..%4d  h=%3d (%4.1f%%)%s' % (i, a, b, b - a + 1, (b - a + 1) * 100.0 / SW, gap))
    prev = b

print('\nCONTENT WIDTH per band')
for i, (a, b) in enumerate(bands):
    xs = [x for x in range(x0 + 2, x1 - 1) for yy in range(a, b + 1) if dist(px[x, yy], bg) > 24]
    if xs:
        print('  %2d x=%4d..%4d w=%3d (%4.1f%%)  inset L=%d R=%d'
              % (i, min(xs), max(xs), max(xs) - min(xs) + 1, (max(xs) - min(xs) + 1) * 100.0 / SW,
                 min(xs) - x0, x1 - max(xs)))


def box(region, pred):
    pts = [(x, y) for y in range(region[1], region[3]) for x in range(region[0], region[2]) if pred(px[x, y])]
    if not pts:
        return None
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    return (min(xs), min(ys), max(xs), max(ys), len(pts))


def is_blue(c):
    return c[2] > 110 and c[2] - c[1] > 40 and c[2] - c[0] > 40


def is_green(c):
    return c[1] > 110 and c[1] - c[2] > 30 and c[1] - c[0] > 40


print('\nCARDS (light phone)')
for nm, f in (('blue', is_blue), ('green', is_green)):
    b = box((x0, 260, x1, 430), f)
    if b:
        print('  %-5s x=%d..%d y=%d..%d  w=%d(%4.1f%%) h=%d(%4.1f%%) inset L=%d R=%d'
              % (nm, b[0], b[2], b[1], b[3], b[2] - b[0] + 1, (b[2] - b[0] + 1) * 100.0 / SW,
                 b[3] - b[1] + 1, (b[3] - b[1] + 1) * 100.0 / SW, b[0] - x0, x1 - b[2]))

print('\nROW CARDS (near-white boxes in the rows region)')
for nm, reg in (('rows', (x0, 440, x1, 620)),):
    for i, yy in enumerate(range(reg[1], reg[3])):
        xs = [x for x in range(x0 + 2, x1 - 1) if sum(px[x, yy]) > 750]
        if xs and len(xs) > 100:
            pass
    # vertical run detection: rows where a wide white run exists
    wr = []
    for yy in range(reg[1], reg[3]):
        xs = [x for x in range(x0 + 2, x1 - 1) if sum(px[x, yy]) > 748]
        wr.append((yy, len(xs), (min(xs), max(xs)) if xs else None))
    runs = []
    cur = None
    for yy, n, ext in wr:
        if n > 200:
            if cur is None:
                cur = [yy, yy, ext]
            else:
                cur[1] = yy
                cur[2] = (min(cur[2][0], ext[0]), max(cur[2][1], ext[1]))
        else:
            if cur:
                runs.append(cur)
                cur = None
    if cur:
        runs.append(cur)
    for a, b, ext in runs:
        print('  row y=%d..%d h=%d(%4.1f%%)  x=%d..%d w=%d(%4.1f%%)'
              % (a, b, b - a + 1, (b - a + 1) * 100.0 / SW, ext[0], ext[1],
                 ext[1] - ext[0] + 1, (ext[1] - ext[0] + 1) * 100.0 / SW))

# --------------------------------------------------------------- dark colours
DW = DARKX[1] - DARKX[0] + 1
scale = DW / float(SW)
dy0 = None
for yy in range(H):
    n = sum(1 for x in range(DARKX[0], DARKX[1]) if dist(px[x, yy], DARKBG) <= 10)
    if n > 150:
        dy0 = yy
        break
print('\nDARK screen x=%d..%d w=%d  top=%d  scale=%.3f' % (DARKX[0], DARKX[1], DW, dy0, scale))

print('DARK colours per band')
for i, (a, b) in enumerate(bands):
    yy = int(dy0 + (a - y0) * scale + (b - a) * scale / 2)
    if yy >= H - 2:
        print('  band %2d  (below image)' % i)
        continue
    s = []
    for frac in (0.08, 0.5, 0.92):
        xx = int(DARKX[0] + DW * frac)
        s.append(hexs(patch(xx, yy)))
    print('  band %2d y=%4d  %s %s %s' % (i, yy, s[0], s[1], s[2]))
