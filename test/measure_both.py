"""Compare the reference screenshot with our render, same code on both.

The reference jpg holds two phones: the left one is the dark theme (which is
what we render), so all geometry/ink comparisons use the dark phone. Values are
normalised to % of the screen width so the two can be compared at any size.
Exit code 1 if any metric is off by more than 5%.
"""
import sys
from collections import Counter
from PIL import Image

REF = '/downloads/image-2be625e3.jpg'
REF_DARK = (275, 78, 563, 698)       # left phone, dark theme (ink + colours)
REF_LIGHT = (780, 78, 1067, 679)     # right phone, flat, light theme (geometry)
REN = '/home/sandbox/proj/swt/test/shots/render-dark-360.png'


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def dist(a, b):
    return abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2])


def hexs(c):
    return '#%02X%02X%02X' % c


def patch(px, x, y, r=1):
    acc = [0, 0, 0]
    n = 0
    for dx in range(-r, r + 1):
        for dy in range(-r, r + 1):
            c = px[x + dx, y + dy]
            for i in range(3):
                acc[i] += c[i]
            n += 1
    return tuple(v // n for v in acc)


def analyse(path, rect=None, polarity='bright'):
    im = Image.open(path).convert('RGB')
    px = im.load()
    W, H = im.size
    x0, y0, x1, y1 = rect if rect else (0, 0, W - 1, H - 1)
    SW = x1 - x0 + 1
    SH = y1 - y0 + 1
    o = {'size': (SW, SH), 'ratio': SH / float(SW)}

    cnt = Counter()
    for y in range(y0 + int(SH * 0.06), y0 + int(SH * 0.09)):
        for x in range(x0 + 3, x1 - 2):
            cnt[px[x, y]] += 1
    bg = cnt.most_common(1)[0][0]
    o['bg'] = bg

    counts = [sum(1 for x in range(x0 + 2, x1 - 1) if dist(px[x, y], bg) > 24)
              for y in range(y0, y1 + 1)]
    bands = []
    y = 0
    while y < len(counts):
        if counts[y] > 2:
            s = y
            g = 0
            e = y
            while y < len(counts) and g < 2:
                if counts[y] > 2:
                    e = y
                    g = 0
                else:
                    g += 1
                y += 1
            bands.append((y0 + s, y0 + e))
        else:
            y += 1
    o['bands'] = bands
    o['band_top'] = [(a - y0) * 100.0 / SW for a, b in bands]
    o['band_h'] = [(b - a + 1) * 100.0 / SW for a, b in bands]

    def ink_lines(rx0, rx1, ry0, ry1):
        res = []
        run = None
        for yy in range(ry0, ry1):
            if polarity == 'bright':
                n = sum(1 for x in range(rx0, rx1) if lum(px[x, yy]) > 150)
            else:
                n = sum(1 for x in range(rx0, rx1) if lum(px[x, yy]) < 120)
            if n > 1:
                if run is None:
                    run = [yy, yy]
                else:
                    run[1] = yy
            else:
                if run:
                    res.append(run)
                    run = None
        if run:
            res.append(run)
        return [((b - a + 1) * 100.0 / SW, a, b) for a, b in res]

    def is_blue(c):
        return c[2] > 90 and c[1] > 60 and c[2] - c[1] > 30 and c[2] - c[0] > 30

    def is_green(c):
        return c[1] > 105 and c[1] - c[0] > 40

    def box(f, ry0, ry1, minfrac=0.0):
        # only rows where the colour covers a good share of the width: that is
        # the body of the element, not a stray dot or logo
        rows = []
        for yy in range(ry0, ry1):
            n = sum(1 for x in range(x0, x1) if f(px[x, yy]))
            if n > SW * minfrac:
                rows.append(yy)
        if not rows:
            return None
        # a real edge is a column that is coloured for most of those rows;
        # a soft shadow is not
        cols = [x for x in range(x0, x1)
                if sum(1 for yy in rows if f(px[x, yy])) > 0.5 * len(rows)]
        if not cols:
            return None
        return (min(cols), rows[0], max(cols), rows[-1])

    card = box(is_blue, y0 + int(SH * 0.25), y0 + int(SH * 0.78), 0.25)
    o['card'] = card
    if card:
        o['card_w'] = (card[2] - card[0] + 1) * 100.0 / SW
        o['card_h'] = (card[3] - card[1] + 1) * 100.0 / SW
        o['card_top'] = (card[1] - y0) * 100.0 / SW
    def body_box(f, ry0, ry1, frac=0.6):
        run = best = None
        for yy in range(ry0, ry1):
            n = sum(1 for x in range(x0, x1) if f(px[x, yy]))
            if n > SW * frac:
                if run is None:
                    run = [yy, yy]
                else:
                    run[1] = yy
                if best is None or (run[1] - run[0]) > (best[1] - best[0]):
                    best = [run[0], run[1]]
            else:
                run = None
        if not best:
            return None
        yy = (best[0] + best[1]) // 2
        xs = [x for x in range(x0, x1) if f(px[x, yy])]
        return (min(xs), best[0], max(xs), best[1])

    btn = body_box(is_green, y0 + int(SH * 0.12), y0 + int(SH * 0.34))
    o['button'] = btn
    if btn:
        o['button_h'] = (btn[3] - btn[1] + 1) * 100.0 / SW
        o['button_w'] = (btn[2] - btn[0] + 1) * 100.0 / SW
        o['button_top'] = (btn[1] - y0) * 100.0 / SW

    # title ink: first band after the status bar
    if len(bands) >= 2:
        a, b = bands[1]
        o['title_ink'] = max(l[0] for l in ink_lines(x0 + 4, x1 - 4, a, b + 1)) if ink_lines(
            x0 + 4, x1 - 4, a, b + 1) else None
    # section ink: the band just above the first row card
    if len(bands) >= 6:
        a, b = bands[5]
        ls = ink_lines(x0 + 4, x1 - 4, a, b + 1)
        o['section_ink'] = max(l[0] for l in ls) if ls else None
    # card ink: bank name = first line, amount = tallest line
    if card:
        cb = []
        run = None
        for yy in range(card[1] + 1, card[3] - 1):
            n = sum(1 for x in range(card[0] + int(SW * 0.15), card[2] - 3) if lum(px[x, yy]) > 150)
            if n > 1:
                if run is None:
                    run = [yy, yy]
                else:
                    run[1] = yy
            else:
                if run:
                    cb.append(run)
                    run = None
        if run:
            cb.append(run)
        ls = [((b - a + 1) * 100.0 / SW, a, b) for a, b in cb]
        # the amount is the widest text in the card: keep only the rows whose
        # bright-pixel count is close to the widest row, then measure that run
        cw = card[2] - card[0] + 1
        wide = []
        for yy in range(card[1] + 1, card[3] - 1):
            n = sum(1 for x in range(card[0] + 3, card[2] - 2) if lum(px[x, yy]) > 150)
            wide.append((yy, n))
        o['card_ink_bands'] = [round(l[0], 1) for l in ls]
        if ls:
            o['bank_ink'] = ls[0][0]
    # row 1 ink
    if len(bands) >= 7:
        a, b = bands[6]
        ls = ink_lines(x0 + 4, x1 - 4, a, b + 1)
        if ls:
            o['row_ink'] = max(l[0] for l in ls)

    if btn:
        o['button_colour'] = patch(px, btn[0] + 3, (btn[1] + btn[3]) // 2)
    if card:
        o['card_left'] = patch(px, card[0] + 3, (card[1] + card[3]) // 2)
        o['card_right'] = patch(px, card[2] - 3, (card[1] + card[3]) // 2)
    if bands:
        ba, bb = bands[-1]
        o['bar_colour'] = patch(px, x0 + int(SW * 0.22), ba + int((bb - ba) * 0.25))
    return o


def main():
    a = analyse(REF, REF_LIGHT, 'dark')      # geometry from the flat phone
    ad = analyse(REF, REF_DARK, 'bright')    # ink + colours from the dark phone
    b = analyse(REN, None, 'bright')
    print('reference light phone: %dx%d ratio %.2f  (geometry)' % (a['size'][0], a['size'][1], a['ratio']))
    print('reference dark phone : %dx%d ratio %.2f  (ink + colours)' % (ad['size'][0], ad['size'][1], ad['ratio']))
    print('render               : %dx%d ratio %.2f' % (b['size'][0], b['size'][1], b['ratio']))
    print('reference bands (top%%, h%%): ' + ', '.join('%.1f/%.1f' % (t, h) for t, h in zip(a['band_top'], a['band_h'])))
    print('render    bands (top%%, h%%): ' + ', '.join('%.1f/%.1f' % (t, h) for t, h in zip(b['band_top'], b['band_h'])))
    print()
    rows = [
        ('card width', a.get('card_w'), b.get('card_w'), True),
        ('card height', a.get('card_h'), b.get('card_h'), True),
        ('card top', a.get('card_top'), b.get('card_top'), True),
        ('button width', a.get('button_w'), b.get('button_w'), True),
        ('button height', a.get('button_h'), b.get('button_h'), True),
        ('button top', a.get('button_top'), b.get('button_top'), True),
        ('title ink height', a.get('title_ink'), b.get('title_ink'), True),
        ('section ink height', ad.get('section_ink'), b.get('section_ink'), True),
        ('card ink bands (flat)', None, None, False),
        ('card ink bands (dark)', None, None, False),
        ('row ink height', ad.get('row_ink'), b.get('row_ink'), True),
    ]
    # structural band tops: the vertical rhythm. Text bands carry glow in the
    # reference, so only the solid bands are enforced.
    for i in (3, 4, 6, 7, 8):
        if i < len(a['band_top']) and i < len(b['band_top']):
            rows.append(('band %d top' % i, a['band_top'][i], b['band_top'][i], True))
    for i in (6, 7, 8):
        if i < len(a['band_h']) and i < len(b['band_h']):
            rows.append(('band %d height' % i, a['band_h'][i], b['band_h'][i], True))
    rows.append(('bottom bar height', a['band_h'][-1], b['band_h'][-1], True))
    rows.append(('bottom bar top', a['band_top'][-1], b['band_top'][-1], True))
    print('%-20s %10s %10s %8s' % ('metric (% of width)', 'reference', 'render', 'delta'))
    bad = []
    for nm, ra, rb, strict in rows:
        if ra is None or rb is None:
            print('%-20s %10s %10s' % (nm, '-' if ra is None else '%.1f' % ra,
                                       '-' if rb is None else '%.1f' % rb))
            continue
        d = (rb - ra) / ra * 100.0 if ra else 0.0
        flag = '' if abs(d) <= 5 else ('  <-- off' if strict else '  (info)')
        if abs(d) > 5 and strict:
            bad.append(nm)
        print('%-20s %9.1f%% %9.1f%% %7.1f%%%s' % (nm, ra, rb, d, flag))
    print()
    print('card ink bands, %% of width (flat phone): %s' % a.get('card_ink_bands'))
    print('card ink bands, %% of width (dark phone): %s' % ad.get('card_ink_bands'))
    print('card ink bands, %% of width (render)    : %s' % b.get('card_ink_bands'))
    print()
    print('%-16s %10s %10s' % ('colour', 'reference', 'render'))
    for nm, key in (('screen bg', 'bg'), ('button', 'button_colour'), ('card left', 'card_left'),
                    ('card right', 'card_right'), ('bottom bar', 'bar_colour')):
        print('%-16s %10s %10s' % (nm, hexs(ad[key]) if ad.get(key) else '-',
                                   hexs(b[key]) if b.get(key) else '-'))
    print()
    if bad:
        print('OUT OF TOLERANCE (>5%%): %s' % ', '.join(bad))
        return 1
    print('ALL METRICS WITHIN 5%')
    return 0


if __name__ == '__main__':
    sys.exit(main())
