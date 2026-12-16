#!/usr/bin/env python3
"""make_vic_data.py OUT.inc: the tables for the character-based VIC-20 version (src/tut20.s), read from src/data.inc.

Rooms: one record a room (colour, the spider's path in pixels, the boulder and crown blocks, twelve rows of bricks).
Blocks are numbered row*8 + column (0-95).  The static characters (bricks, ladders, status icons), the shapes the
program draws itself, the soprano pitch table (BBC pitches 50-184, PAL) and the closing tune."""
import os, re, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def tables():
    t, cur = {}, None
    for line in open(os.path.join(HERE, 'src', 'data.inc')):
        line = line.split(';')[0].rstrip()
        if line.startswith('.'):
            if line.startswith('.byte') and cur:
                pass
            else:
                cur = None
                continue
        m = re.match(r'([a-z_0-9]+):\s*(.*)$', line)
        if m:
            cur = m.group(1); t[cur] = []; line = m.group(2)
        m = re.match(r'\s*\.byte\s+(.*)$', line)
        if m and cur:
            for v in m.group(1).split(','):
                v = v.strip()
                if v.startswith('$'): t[cur].append(int(v[1:], 16))
                elif v.isdigit(): t[cur].append(int(v))
                else: t[cur].append(v)
    return t

VIC = {0: 0, 1: 2, 2: 5, 3: 7, 4: 6, 5: 4, 6: 3, 7: 1}    # BBC colour -> VIC colour code

def s8(v): return v - 256 if v > 127 else v

def row(name, vals):
    out = []
    for i in range(0, len(vals), 16):
        out.append(('%-12s' % (name + ':' if i == 0 else '')) + '.byte ' + ','.join('$%02X' % (v & 255) for v in vals[i:i + 16]))
    return '\n'.join(out)

def main():
    t = tables()
    o = ['; made by tools/make_vic_data.py from src/data.inc - do not edit']
    rec = []
    for p in range(17):
        c = VIC[t['room_colour'][p]]
        s1, s2, s3, s4 = (t['room_' + k][p] for k in ('s1', 's2', 's3', 's4'))
        sx, sy = s8(t['room_sx'][p]), s8(t['room_sy'][p])
        if p < 16:
            bx, by = t['boulder_x'][p] - 1, t['boulder_y'][p] - 1
            cx, cy = t['crown_x'][p] - 1, t['crown_y'][p] - 1
            hole, crown = by * 8 + bx, cy * 8 + cx
            spider = [16 * s1 - 16, 16 * s2 - 8, 16 * s3 - 16, 16 * s4 - 8, sx // 8, -sy // 4]
        else:
            hole = crown = 255
            spider = [0] * 6
        bricks = [t['room_row%d' % r][p] for r in range(12)]
        rec.append([c] + spider + [hole, crown] + bricks)
    assert all(len(r) == 21 for r in rec)
    o.append('ROOMREC = 21     ; colour, spider x0 y0 x1 y1 dx dy (pixels), hole block, crown block, bricks (12 rows, bit n = column n)')
    o.append(row('rooms', sum(rec, [])))
    keys = [(t['key_room'][i], (t['key_y'][i] - 1) * 8 + t['key_x'][i] - 1) for i in range(5)]
    doors = [(t['door_room'][i], (t['door_y'][i] - 1) * 8 + t['door_x'][i] - 1) for i in range(5)]
    o.append(row('key_room', [k[0] for k in keys]))
    o.append(row('key_blk', [k[1] for k in keys]))
    o.append(row('door_room', [d[0] for d in doors]))
    o.append(row('door_blk', [d[1] for d in doors]))
    sh = t['shapes']                         # VDU23 characters 224-246, 8 bytes each
    g = lambda c: sh[(c - 224) * 8:(c - 223) * 8]
    # the static characters 0-8: blank, brick top, brick bottom left / right, ladder left / right, status man, key, crown
    o.append('.segment "STATICS"     ; loaded at $1C00: characters 0-8')
    o.append(row('statics', [0] * 8 + g(224) + g(225) + g(226) + g(227) + g(228) + g(232) + g(242) + g(231)))
    o.append('.code')
    o.append(row('man_shapes', sum((g(c) for c in range(232, 242)), [])))   # 232-241
    o.append(row('spider_shape', g(245) + g(246)))
    o.append(row('door_shape', g(243) + g(244)))
    o.append(row('boulder_shape', g(229) + g(230)))
    o.append('key_shape = statics + 7 * 8      ; the status icons are the same shapes')
    o.append('crown_shape = statics + 8 * 8')
    # soprano voice values for BBC pitches 50 and 75 (the step and the rung), then 120-184 (PAL): the voice sounds
    # clk / (64 * (127 - n)) Hz; the alto voice, an octave lower for the same value, plays pitch p with the entry for p + 48.
    # NTSC: the program scales 127 - n by 0.922 at start.  SOP0: the pitch of entry 2 less 2, so 120 + 48 - SOP0 is its index.
    def val(p):
        f = 261.63 * 2 ** ((p - 53) / 48)
        return max(0, min(126, round(127 - 1108405 / (64 * f))))
    sop = [val(50), val(75)] + [val(p) for p in range(120, 185)]
    o.append('SOP0 = 118')
    o.append('SOPN = %d' % len(sop))
    o.append('.segment "ZPD"         ; copied to zero page at start')
    o.append(row('sop', sop))
    o.append('.code')
    o.append(row('tune_step', t['tune_step']))
    o.append(row('tune_len', t['tune_len']))
    open(sys.argv[1], 'w').write('\n'.join(o) + '\n')

if __name__ == '__main__':
    main()
