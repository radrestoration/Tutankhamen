#!/usr/bin/env python3
"""The original's room data (bbc/TUTAN.bas DATA lines), parsed: rooms, keys, doors, boulders, crowns.  Used by the build (tools/make_data.py) and to print maps."""
import os, re
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def data_lines(first, last):
    out = []
    for line in open(os.path.join(HERE, 'bbc', 'TUTAN.bas'), encoding='latin-1'):
        m = re.match(r'(\d+)DATA (.*)', line.rstrip('\n'))
        if m and first <= int(m.group(1)) <= last:
            out += [x.strip() for x in m.group(2).split(',')]
    return out

def load():
    d = [int(x) for x in data_lines(2300, 2390)]
    keys = [tuple(d[i*3:i*3+3]) for i in range(5)]; d = d[15:]
    doors = [tuple(d[i*3:i*3+3]) for i in range(5)]; d = d[15:]
    boulders = [tuple(d[i*2:i*2+2]) for i in range(16)]; d = d[32:]
    crowns = [tuple(d[i*2:i*2+2]) for i in range(16)]; d = d[32:]
    assert not d
    r = data_lines(2830, 3160)
    rooms = []
    for i in range(17):
        c, s1, s2, s3, s4, sx, sy = [int(x) for x in r[i*8:i*8+7]]
        w = r[i*8+7]; rows = [int(w[k*2:k*2+2], 16) for k in range(12)]
        rooms.append(dict(colour=c, s1=s1, s2=s2, s3=s3, s4=s4, sx=sx, sy=sy, rows=rows))
    return rooms, keys, doors, boulders, crowns

def brick(rows, c, r):
    if r < 0 or r > 11: return False
    return bool(rows[r] >> c & 1)

def ladder(rows, c, r):
    """PROCscreen 2560-2590: columns 1-6, an empty block with an empty block above or below (outside the room counts as empty)."""
    return 1 <= c <= 6 and not brick(rows, c, r) and (not brick(rows, c, r + 1) or not brick(rows, c, r - 1))

if __name__ == '__main__':
    rooms, keys, doors, boulders, crowns = load()
    for p in range(1, 18):
        rm = rooms[p - 1]
        obj = {}
        for i, (room, x, y) in enumerate(keys):
            if room == p: obj[(x - 1, y - 1)] = 'k%d' % i
        for i, (room, x, y) in enumerate(doors):
            if room == p: obj[(x - 1, y - 1)] = 'D%d' % i
        if p <= 16:
            bx, by = boulders[p - 1]; obj[(bx - 1, by - 1)] = 'B'
            cx, cy = crowns[p - 1]; obj[(cx - 1, cy - 1)] = obj.get((cx - 1, cy - 1), '') + 'C'
        print('room', p, rm)
        for r in range(12):
            s = ''
            for c in range(8):
                o = obj.get((c, r), '')
                cell = '##' if brick(rm['rows'], c, r) else ('H ' if ladder(rm['rows'], c, r) else '. ')
                if o: cell = (o + ' ')[:2] + ('*' if cell[0] == 'H' else '')
                s += cell[:3].ljust(3)
            print('   ', s)
