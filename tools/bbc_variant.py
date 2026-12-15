#!/usr/bin/env python3
"""A test disc of the original with some lines replaced (start in another room, at another place): never shipped.
    bbc_variant.py OUT.ssd 'LINE TEXT' ...      e.g. '1790P%=1:G%=2'  (each replaces the line with that number)"""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import radtools
sys.path.insert(0, os.path.join(radtools.RAD, 'bbc'))
import tok, dfs
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = open(os.path.join(here, 'bbc', 'TUTAN.bas'), encoding='latin-1').read().split('\n')
for new in sys.argv[2:]:
    n = re.match(r'\s*(\d+)', new).group(1)
    src = [new if re.match(r'\s*' + n + r'\D', l) else l for l in src]
prog = tok.tokenise('\n'.join(src))
open(sys.argv[1], 'wb').write(dfs.build_ssd([('!BOOT', 0, 0, b'CHAIN"TUTAN"\r'), ('TUTAN', 0x1900, 0x802B, prog)], title='TUTAN', boot_option=3))
