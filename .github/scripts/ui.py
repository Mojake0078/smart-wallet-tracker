import re
import sys

# Reads a uiautomator dump and prints either every visible label (list mode) or
# the centre of the first node whose text/content-desc contains a needle.
path = sys.argv[1]
mode = sys.argv[2]

xml = open(path, encoding='utf-8', errors='replace').read()
nodes = re.findall(r'<node[^>]*>', xml)


def attr(node, key):
    m = re.search(key + r'="([^"]*)"', node)
    return m.group(1) if m else ''


def bounds(node):
    m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', attr(node, 'bounds'))
    if not m:
        return None
    x1, y1, x2, y2 = (int(v) for v in m.groups())
    return (x1 + x2) // 2, (y1 + y2) // 2


if mode == 'list':
    seen = set()
    for node in nodes:
        label = (attr(node, 'text') + '|' + attr(node, 'content-desc')).strip('|')
        if not label.strip():
            continue
        point = bounds(node)
        line = '%s  @%s,%s' % (label[:80], point[0] if point else '?',
                               point[1] if point else '?')
        if line in seen:
            continue
        seen.add(line)
        print(line)
    sys.exit(0)

needle_class = sys.argv[3] if len(sys.argv) > 3 else ''

if mode == 'class':
    # find the first node whose class contains the needle (e.g. EditText)
    for node in nodes:
        if needle_class in attr(node, 'class'):
            point = bounds(node)
            if point:
                print('%d %d' % point)
                sys.exit(0)
    print('NOTFOUND')
    sys.exit(1)

needle = mode
for node in nodes:
    label = attr(node, 'text') + ' ' + attr(node, 'content-desc')
    if needle in label:
        point = bounds(node)
        if point is None:
            continue
        print('%d %d' % point)
        sys.exit(0)
print('NOTFOUND')
sys.exit(1)
