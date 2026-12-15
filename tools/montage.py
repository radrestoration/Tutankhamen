#!/usr/bin/env python3
"""montage.py OUT.png A.png B.png ...: screenshots side by side (for looking at a run's screens at once)."""
import sys
from PIL import Image
ims = [Image.open(n).convert('RGB') for n in sys.argv[2:]]
w = sum(i.size[0] for i in ims); h = max(i.size[1] for i in ims)
out = Image.new('RGB', (w, h)); x = 0
for i in ims: out.paste(i, (x, 0)); x += i.size[0]
out.save(sys.argv[1])
