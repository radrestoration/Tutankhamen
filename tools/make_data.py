#!/usr/bin/env python3
"""make_data.py OUT.inc: the game's tables for the 6502 ports, read from the original listing (bbc/TUTAN.bas).
Rooms, keys, doors, boulders, crowns (tools/rooms.py), the VDU23 shapes 224-246, the closing tune, and SID (or, .ifdef VIC20, VIC-20) pitch tables for BBC SOUND pitches 0-255."""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rooms as R

def glyphs():
    g = {}
    for line in open(os.path.join(R.HERE, 'bbc', 'TUTAN.bas'), encoding='latin-1'):
        m = re.match(r'\d+VDU23,(\d+),([-\d,]+)$', line.strip())
        if m and 224 <= int(m.group(1)) <= 246:
            g[int(m.group(1))] = [int(v) & 255 for v in m.group(2).split(',')]
    assert sorted(g) == list(range(224, 247)), sorted(g)
    return [g[c] for c in range(224, 247)]

def tune():
    return [int(x) for x in R.data_lines(3320, 3320)]

def sidfreq(p, clk):
    f = 261.63 * 2 ** ((p - 53) / 48)       # BBC SOUND pitch 53 = middle C, 4 steps a semitone
    return min(65535, round(f * 16777216 / clk))

def vicval(p, clk, div):
    # a VIC-20 voice sounds clk / (div * (127 - n)) Hz (n = its register's low 7 bits; div 128 alto, 64 soprano), measured in xvic
    f = 261.63 * 2 ** ((p - 53) / 48)
    return max(0, min(126, round(127 - clk / (div * f))))

def row(name, vals):
    out = []
    for i in range(0, len(vals), 16):
        out.append(('%-14s' % (name + ':' if i == 0 else '')) + '.byte ' + ','.join('$%02X' % v for v in vals[i:i + 16]))
    return '\n'.join(out)

def main():
    rooms, keys, doors, boulders, crowns = R.load()
    o = ["; the game's tables, made by tools/make_data.py (`make data`) from the original listing in bbc/TUTAN.bas, which is not kept here - do not edit"]
    for f in ('colour', 's1', 's2', 's3', 's4', 'sx', 'sy'):
        o.append(row('room_' + f, [rm[f] & 255 for rm in rooms]))
    for r in range(12):
        o.append(row('room_row%d' % r, [rm['rows'][r] for rm in rooms]))
    o.append('room_rows_lo:  .byte ' + ','.join('<room_row%d' % r for r in range(12)))
    o.append('room_rows_hi:  .byte ' + ','.join('>room_row%d' % r for r in range(12)))
    for name, t in (('key', keys), ('door', doors)):
        for i, f in enumerate(('room', 'x', 'y')):
            o.append(row('%s_%s' % (name, f), [v[i] for v in t]))
    for name, t in (('boulder', boulders), ('crown', crowns)):
        for i, f in enumerate(('x', 'y')):
            o.append(row('%s_%s' % (name, f), [v[i] for v in t]))
    g = glyphs()
    o.append(row('shapes', [b for gl in g for b in gl]))
    t = tune()
    o.append(row('tune_step', [v & 255 for v in t[0::2]]))
    o.append(row('tune_len', t[1::2]))
    o.append('.ifndef VIC20')
    for std, clk in (('pal', 985248), ('ntsc', 1022727)):
        fr = [sidfreq(p, clk) for p in range(256)]
        o.append(row('pitch_%s_lo' % std, [v & 255 for v in fr]))
        o.append(row('pitch_%s_hi' % std, [v >> 8 for v in fr]))
    o.append('.else')
    for std, clk in (('pal', 1108405), ('ntsc', 1022727)):
        o.append(row('alto_%s' % std, [vicval(p, clk, 128) for p in range(256)]))
        o.append(row('sop_%s' % std, [vicval(p, clk, 64) for p in range(256)]))
    o.append('.endif')
    def sc(c):              # ASCII -> C64 screen code in the upper/lower case character set
        if 97 <= c <= 122: return c - 96
        if 65 <= c <= 90: return c
        if 32 <= c <= 63: return c
        return c & 31
    o.append(row('ascii_sc', [sc(c) for c in range(128)]))
    open(sys.argv[1], 'w').write('\n'.join(o) + '\n')

main()
