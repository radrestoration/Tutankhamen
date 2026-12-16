#!/usr/bin/env python3
"""make_d64.py GAME.PRG OUT.D64 [TITLE] [NAME=FILE.PRG ...]: the disk image (GAME.PRG as GAME, or the NAME=FILE files in order), with rad-tools' c64/d64.py (add the loading-screen programs before the game the same way).
`import d64` is the port's stand-in for rad-tools/c64/d64.py (made by rad-tools/templates/new-port.py)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import d64


def main():
    prg, out = sys.argv[1], sys.argv[2]
    rest = sys.argv[3:]
    files = [a.split('=', 1) for a in rest if '=' in a] or [('GAME', prg)]
    rest = [a for a in rest if '=' not in a]
    title = (rest[0] if rest else 'GAME').upper()
    d = d64.D64(title[:16], 'RD')
    for name, f in files:
        d.add_prg(name.upper(), open(f, 'rb').read())
    open(out, 'wb').write(d.image())
    print(f'wrote {out}')


main()
