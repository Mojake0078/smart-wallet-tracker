#!/usr/bin/env python3
"""يبني أصول اللوجوهات: نسخة لكل ثيم، شفافة، مقتوصة، ومتسمّاة بالدومين.

كل علامة ليها ملفان: `<slug>-on-light.png` (حبر غامق/ألوان على خلفية فاتحة)
و`<slug>-on-dark.png` (حبر فاتح/ألوان على خلفية غامقة). التطبيق بيختار الملف
حسب الثيم، والخلفية (البلاطة) بقت من الثيم كمان — مفيش بلاطة بيضا مطبوخة جوه
الصورة، وده اللي كان بيخلي لوجوهات تختفي في الوضع الغامق.

المصادر في `tool/logo_sources/`، وكل مصدر مسجّل في `tool/logo_sources.json`
بأصله (لينك الموقع الرسمي أو ملف الحزمة القديم) وتاريخ الجلب.

الاستخدام:  python3 tool/build_logos.py [--check]
"""
from __future__ import annotations

import io
import json
import os
import sys
from dataclasses import dataclass

from PIL import Image, ImageDraw, ImageChops

try:
    import cairosvg
except ImportError:  # SVG optional: the tool still handles PNG sources
    cairosvg = None

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCES = os.path.join(ROOT, 'tool', 'logo_sources')
REGISTRY = os.path.join(ROOT, 'tool', 'logo_sources.json')

HEIGHT = 160            # canvas height for every asset
PAD = 0.04              # transparent margin around the mark
DARK_INK = (22, 32, 42)         # ink for the light theme
LIGHT_INK = (242, 245, 247)     # ink for the dark theme
LIGHT_TILE = (255, 255, 255)
DARK_TILE = (22, 32, 42)


def load(path: str) -> Image.Image:
    if path.lower().endswith('.svg'):
        if cairosvg is None:
            raise SystemExit('cairosvg is required for SVG sources: pip install cairosvg')
        png = cairosvg.svg2png(url=path, output_height=512, background_color=None)
        im = Image.open(io.BytesIO(png))
    else:
        im = Image.open(path)
    return im.convert('RGBA')


def strip_plate(im: Image.Image) -> Image.Image:
    """يشيل البلاطة المطبوخة (أبيض/أسود/لون واحد ورا العلامة).

    بيمشي من حدود الصورة جوه، فبيسيب أي لون فاتح/غامق جوه العلامة نفسها (زي
    نقطة بيضا في نص رمز) وما بيمسحهوش.
    """
    w, h = im.size
    px = im.load()
    # لون الخلفية = أكثر لون متكرر على الحدود
    border = []
    step = max(1, min(w, h) // 100)
    for x in range(0, w, step):
        border.append(px[x, 0][:3])
        border.append(px[x, h - 1][:3])
    for y in range(0, h, step):
        border.append(px[0, y][:3])
        border.append(px[w - 1, y][:3])
    if not border:
        return im
    bg = max(set(border), key=border.count)
    opaque_ratio = sum(1 for x in range(0, w, step) for y in range(0, h, step)
                       if px[x, y][3] > 200) / max(1, len(range(0, w, step)) * len(range(0, h, step)))
    if opaque_ratio < 0.6:
        return im  # already transparent enough, no plate to remove

    tol = 26
    seen = bytearray(w * h)
    stack = []
    for x in range(w):
        stack.append((x, 0)); stack.append((x, h - 1))
    for y in range(h):
        stack.append((0, y)); stack.append((w - 1, y))
    while stack:
        x, y = stack.pop()
        if x < 0 or y < 0 or x >= w or y >= h:
            continue
        i = y * w + x
        if seen[i]:
            continue
        r, g, b, a = px[x, y]
        if a == 0:
            seen[i] = 1
            continue
        if abs(r - bg[0]) > tol or abs(g - bg[1]) > tol or abs(b - bg[2]) > tol:
            continue
        seen[i] = 1
        px[x, y] = (r, g, b, 0)
        stack.append((x + 1, y)); stack.append((x - 1, y))
        stack.append((x, y + 1)); stack.append((x, y - 1))
    return im


def trim(im: Image.Image) -> Image.Image:
    alpha = im.getchannel('A').point(lambda v: 255 if v > 12 else 0)
    box = alpha.getbbox()
    if box is None:
        raise SystemExit('empty asset')
    return im.crop(box)


def normalize(im: Image.Image) -> Image.Image:
    im = trim(im)
    scale = HEIGHT / im.height
    w = max(1, round(im.width * scale))
    im = im.resize((w, HEIGHT), Image.LANCZOS)
    pad = round(HEIGHT * PAD)
    canvas = Image.new('RGBA', (w + pad * 2, HEIGHT + pad * 2), (0, 0, 0, 0))
    canvas.paste(im, (pad, pad), im)
    return canvas


def ink_stats(im: Image.Image) -> dict:
    """حبر العلامة: متوسط الإضاءة وأقصى تشبّع، مقاسين على البكسلات المرئية."""
    px = im.load()
    w, h = im.size
    step = max(1, min(w, h) // 120)
    lums, chromas = [], []
    for x in range(0, w, step):
        for y in range(0, h, step):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            lums.append((0.2126 * r + 0.7152 * g + 0.0722 * b) / 255)
            chromas.append(max(r, g, b) - min(r, g, b))
    if not lums:
        raise SystemExit('asset has no visible pixels')
    return {
        'mean_lum': round(sum(lums) / len(lums), 3),
        'max_chroma': max(chromas),
        'mono': max(chromas) < 45,
    }


def recolor(im: Image.Image, color: tuple[int, int, int]) -> Image.Image:
    out = Image.new('RGBA', im.size, color + (0,))
    out.putalpha(im.getchannel('A'))
    return out


def brighten(im: Image.Image, factor: float = 1.0) -> Image.Image:
    """يفتّح العلامة الملونة مع الحفاظ على صبغتها، عشان تبان على خلفية غامقة."""
    out = im.copy()
    px = out.load()
    w, h = out.size
    for x in range(w):
        for y in range(h):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            r2 = min(255, round(255 - (255 - r) * (1 - 0.55 * factor)))
            g2 = min(255, round(255 - (255 - g) * (1 - 0.55 * factor)))
            b2 = min(255, round(255 - (255 - b) * (1 - 0.55 * factor)))
            px[x, y] = (r2, g2, b2, a)
    return out


def adapt(im: Image.Image, tile: tuple[int, int, int], target: float = 3.0) -> Image.Image:
    """يعدّل إضاءة العلامة الملونة لو تضادها مع البلاطة أقل من [target]، بنفس الصبغة."""
    if worst_contrast(im, tile) >= target:
        return im
    tile_lum = 0.2126 * _lin(tile[0]) + 0.7152 * _lin(tile[1]) + 0.0722 * _lin(tile[2])
    out = im.copy()
    px = out.load()
    w, h = out.size
    light_tile = tile_lum > 0.5
    for x in range(w):
        for y in range(h):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            lum = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255
            if light_tile and lum > 0.30:
                k = 0.30 / max(lum, 1e-3)
                px[x, y] = (round(r * k), round(g * k), round(b * k), a)
            elif (not light_tile) and lum < 0.68:
                k = (0.68 - lum) / max(1 - lum, 1e-3)
                px[x, y] = (round(r + (255 - r) * k), round(g + (255 - g) * k),
                            round(b + (255 - b) * k), a)
    return out


def _lin(v: int) -> float:
    """تحويل قناة sRGB لضوء خطّي — التباين في WCAG بيتحسب على الضوء الخطي،
    مش على المتوسط المباشر، وده اللي كان بيخلّي الأزرق المتوسط يبان «ضعيف»."""
    c = v / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def pixel_lums(im: Image.Image) -> list[float]:
    px = im.load()
    w, h = im.size
    out = []
    for x in range(w):
        for y in range(h):
            r, g, b, a = px[x, y]
            if a >= 240:
                out.append(0.2126 * _lin(r) + 0.7152 * _lin(g) + 0.0722 * _lin(b))
    out.sort()
    return out


def fail_share(im: Image.Image, tile: tuple[int, int, int], target: float = 3.0) -> float:
    """نسبة بكسلات الحبر اللي تضادها مع البلاطة أقل من [target].

    المتوسط بيخدع: علامة أغلبها لون فاتح وكلمة سودا صغيرة بتعدّي في المتوسط
    والكلمة نفسها مش مقروءة. الرقم ده بيقيس الكلمة نفسها.
    """
    lums = pixel_lums(im)
    if not lums:
        return 1.0
    bad = sum(1 for l in lums if contrast(l, tile) < target)
    return round(bad / len(lums), 3)


def worst_contrast(im: Image.Image, tile: tuple[int, int, int]) -> float:
    """تضاد أضعف ٥٪ من بكسلات العلامة — الجزء اللي بيحدد لو العلامة مقروءة فعلاً."""
    lums = pixel_lums(im)
    if not lums:
        return 1.0
    idx = max(0, int(len(lums) * 0.05) - 1)
    return contrast(lums[idx], tile)


def contrast(lum: float, tile: tuple[int, int, int]) -> float:
    tl = 0.2126 * _lin(tile[0]) + 0.7152 * _lin(tile[1]) + 0.0722 * _lin(tile[2])
    hi, lo = max(lum, tl), min(lum, tl)
    return round((hi + 0.05) / (lo + 0.05), 2)


@dataclass
class Built:
    slug: str
    kind: str
    light: str
    dark: str
    stats_light: dict
    stats_dark: dict
    adjusted: bool
    light_img: Image.Image
    dark_img: Image.Image


def build(entry: dict) -> Built:
    slug = entry['slug']
    kind = entry['kind']
    out_dir = os.path.join(ROOT, 'assets', 'instalments' if kind == 'provider' else 'logos')
    os.makedirs(out_dir, exist_ok=True)

    light_src = entry['source']
    im = normalize(strip_plate(load(light_src if os.path.isabs(light_src) else os.path.normpath(os.path.join(SOURCES, light_src)))))
    stats = ink_stats(im)

    if stats['mono']:
        light_art = recolor(im, DARK_INK)
        dark_art = recolor(im, LIGHT_INK)
        adjusted = False
    else:
        # علامة ملونة: بنحافظ على ألوانها، وبنعدّل الإضاءة بس لو التضاد مش كفاية
        # على البلاطة اللي هتقعد عليها. الصبغة (hue) بتفضل زي ما هي.
        # مفيش تلوين مخترع: ألوان البراند تفضل زي ما هي. الترتيب:
        # (١) نسخة بيضا رسمية من البراند، (٢) بلاطة فاتحة للعلامة دي في الثيمين.
        light_art = im
        dark_art = None
        adjusted = False

    # لو العلامة عندها مصدر خاص بالوضع الغامق (نسخة بيضا رسمية) بنستخدمه
    white_src = entry.get('source_dark')
    if white_src:
        dark_art = normalize(strip_plate(load(white_src if os.path.isabs(white_src) else os.path.normpath(os.path.join(SOURCES, white_src)))))

    light_path = os.path.join(out_dir, f'{slug}-on-light.png')
    light_art.save(light_path, optimize=True)
    dark_path = os.path.join(out_dir, f'{slug}-on-dark.png')
    if dark_art is not None:
        dark_art.save(dark_path, optimize=True)
        dark_rel = os.path.relpath(dark_path, ROOT)
    else:
        if os.path.exists(dark_path):
            os.remove(dark_path)
        dark_rel = ''

    # علامة حبر أبيض على شفاف (زي فودافون كاش): بتقرا على البلاطة الغامقة
    # وبتهرب على الفاتحة. دي بتاخد بلاطة غامقة ثابتة في الثيمين.
    if dark_rel == '' and fail_share(light_art, DARK_TILE) <= 0.02 and fail_share(light_art, LIGHT_TILE) > 0.02:
        light_art.save(dark_path, optimize=True)
        dark_rel = os.path.relpath(dark_path, ROOT)
        dark_art = light_art

    return Built(slug, kind, os.path.relpath(light_path, ROOT), dark_rel,
                 ink_stats(light_art), ink_stats(dark_art or light_art), adjusted,
                 light_art, dark_art)


def main() -> int:
    registry = json.load(open(REGISTRY, encoding='utf-8'))
    built: list[Built] = []
    for entry in registry:
        try:
            built.append(build(entry))
        except Exception as exc:  # keep going: one bad source must not stop the set
            print(f"FAIL {entry['slug']}: {exc}")

    manifest = []
    for b in built:
        light_fail = fail_share(b.light_img, LIGHT_TILE)
        if b.dark_img is not None:
            dark_fail = fail_share(b.dark_img, DARK_TILE)
            plate = 'theme'
            if light_fail > 0.02 and dark_fail <= 0.02:
                plate = 'dark'
        else:
            dark_fail = light_fail
            plate = 'light'
        # قرار محسوم بالعين على علامة معيّنة بيغلب القاعدة الأوتوماتيكية
        override = next((e.get('plate') for e in registry if e['slug'] == b.slug), None)
        if override in ('light', 'dark', 'theme'):
            plate = override
            if override == 'dark' and not b.dark:
                dark_path = b.light.replace('-on-light.png', '-on-dark.png')
                b.light_img.save(dark_path, optimize=True)
                b.dark = os.path.relpath(dark_path, ROOT)
                dark_fail = fail_share(b.light_img, DARK_TILE)
        manifest.append({
            'slug': b.slug,
            'kind': b.kind,
            'light': b.light,
            'dark': b.dark,
            'plate': plate,
            'ink_light': b.stats_light,
            'ink_dark': b.stats_dark,
            'fail_light': light_fail,
            'fail_dark': dark_fail,
        })
    out = os.path.join(ROOT, 'assets', 'logos', 'logo_manifest.json')
    json.dump(manifest, open(out, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)

    names = {e['slug']: e.get('name_ar') or e.get('name_en') or e['slug'] for e in registry}
    bad_light = [m for m in manifest if m['fail_light'] > 0.02]
    bad_dark = [m for m in manifest if m['fail_dark'] > 0.02]
    print(f'built {len(manifest)} marks -> {out}')
    print(f"light-plate fails ({len(bad_light)}): " + ', '.join(f"{m['slug']} ({m['fail_light']:.0%})" for m in bad_light))
    print(f"dark-plate fails ({len(bad_dark)}): " + ', '.join(f"{m['slug']} ({m['fail_dark']:.0%})" for m in bad_dark))
    return 0


if __name__ == '__main__':
    sys.exit(main())
