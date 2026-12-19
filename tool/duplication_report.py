#!/usr/bin/env python3
"""قياس التكرار في كود Dart — بند ٦١.

بيقرا كل ملفات lib/**/*.dart، بيطبّع السطور (من غير تعليقات ولا مسافات)، وبيعتبار
أي بلوك من N سطور متتابعة متطابق ظهر في مكانين مختلفين «تكرار». بيطبع نسبة
السطور المكررة وأكبر المجموعات. قياس، مش بوابة: بيطلع بكود خروج 0 دايماً.

    python3 tool/duplication_report.py [--min-lines 6] [--top 10] [--root lib]
"""
import argparse
import hashlib
import os
import sys
from collections import defaultdict


def normalize(line: str) -> str:
    return ' '.join(line.split('//', 1)[0].split())


def collect(root: str):
    files = []
    for base, _, names in os.walk(root):
        for name in sorted(names):
            if name.endswith('.dart'):
                files.append(os.path.join(base, name))
    return sorted(files)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument('--root', default='lib')
    parser.add_argument('--min-lines', type=int, default=6)
    parser.add_argument('--top', type=int, default=10)
    args = parser.parse_args()

    sequences = []
    total_lines = 0
    for path in collect(args.root):
        with open(path, encoding='utf-8') as handle:
            lines = [normalize(line) for line in handle]
        kept = [(index + 1, text) for index, text in enumerate(lines) if text]
        total_lines += len(kept)
        sequences.append((path, kept))

    windows = defaultdict(list)
    for path, kept in sequences:
        texts = [text for _, text in kept]
        for start in range(0, max(0, len(texts) - args.min_lines + 1)):
            block = tuple(texts[start:start + args.min_lines])
            digest = hashlib.sha1('\n'.join(block).encode()).hexdigest()
            windows[digest].append((path, kept[start][0], block[0]))

    duplicated = defaultdict(set)
    groups = []
    for places in windows.values():
        if len({(path, line) for path, line, _ in places}) < 2:
            continue
        groups.append((len(places), places))
        for path, line, _ in places:
            for offset in range(args.min_lines):
                duplicated[path].add(line + offset)

    duplicated_lines = sum(len(lines) for lines in duplicated.values())
    share = 100.0 * duplicated_lines / total_lines if total_lines else 0.0
    print(f'files={len(sequences)} code_lines={total_lines} '
          f'duplicated_lines={duplicated_lines} share={share:.1f}% '
          f'clone_groups={len(groups)} min_lines={args.min_lines}')
    groups.sort(key=lambda item: (-item[0], item[1][0]))
    for count, places in groups[:args.top]:
        print(f'  x{count} {places[0][2][:70]!r} -> '
              + ', '.join(f'{os.path.basename(p)}:{l}' for p, l, _ in places[:4]))
    return 0


if __name__ == '__main__':
    sys.exit(main())
