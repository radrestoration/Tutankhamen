#!/usr/bin/env python3
"""Build the reference BBC disc from bbc/TUTAN.bas (the original listing, byte-exact when tokenised): !BOOT chains the game.
    make_bbc_ssd.py OUT.ssd"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import radtools
rad = radtools.RAD
sys.path.insert(0, os.path.join(rad, 'bbc'))
import tok, dfs
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
prog = tok.tokenise(open(os.path.join(here, 'bbc', 'TUTAN.bas'), encoding='latin-1').read())
boot = b'CHAIN"TUTAN"\r'
open(sys.argv[1], 'wb').write(dfs.build_ssd([('!BOOT', 0, 0, boot), ('TUTAN', 0x1900, 0x802B, prog)], title='TUTAN', boot_option=3))
