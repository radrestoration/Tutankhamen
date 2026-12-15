# The Tombs of Tutankhamen - C64 and VIC-20 ports: notes

Working notes (what was decided and why, what is open).  User-facing text is in README.md; release history in CHANGELOG.md.

## Layout

| | |
|---|---|
| `src/` | `data.inc` (the game's tables, made from the listing by `make data`), `main.s` (the game, shared), `gfx.s`, `snd.s`; C64: `c64.s`, `c64.inc`, `c64.cfg`; VIC-20 (`-D VIC20`): `vic20.s`, `vic20.inc`, `render_vic.s`, `vic20.cfg` |
| `tools/` | build tools; `d64.py`, `simc64.py` ... are stand-ins for rad-tools modules (`new-port.py` made them) |
| `tests/` | headless tests on rad-tools' C64 machine |
| `bbc/` | not kept: put the original listing there as `TUTAN.bas` (from https://www.bbcmicro.co.uk/game.php?id=486) for `make data` and the BBC reference disc |
| `build/` | everything made (ignored) |

Shared code: `rad-tools/common` (palette, pixel packing, sound numbers, screenshots, the test machines), `rad-tools/c64` (PAL / NTSC timing, SID driver, d64, loader).
Lessons from earlier ports: `rad-tools/docs/PORTING-NOTES.md`.  Releasing: `rad-tools/docs/RELEASE-CHECKLIST.md`.

## Decisions

- Logic: `main.s` follows TUTAN.bas procedure by procedure and keeps a copy of the BBC MODE 2 screen in logical colours (the
  "scene", 16 bytes a character cell).  `POINT` reads the scene plus the man and spider, so walls, ladders and collisions behave
  as on the BBC without working them out again.  Original quirks kept: a key scores again each pass the man stands on it, and a
  six-digit score shows the BBC's five extra zeros (C64 only, see below).
- C64 screen: multicolour bitmap at $6000 (screen $5C00), the scene at $8000, font copied to $C000.  Man and spider are sprites.
  A cell with four colours shows the fourth as the third.  The SCORE and KEYS status lines are merged into one line, so the room
  keeps its 24 rows.
- VIC-20 memory: needs +24K (BLK1-3).  The scene alone is 12.5K even keeping only the 32 MODE 2 columns the game draws in
  (cols 4..35), and the code is about 11K.  An unexpanded or +8K machine would need the logic rewritten to test walls from the
  room data instead of the screen; not done, as that is no longer the original's logic.  Layout: chars $1000-$1CFF, screen
  $1E00, code $2000-$4DFF, scene $4E00-$7FFF.  The PRG loads at $1201 (BASIC start with +24K); a `SYS4621` stub moves the
  payload up to $2000, whole pages, top page first.
- VIC-20 screen: 16 x 13 double-height characters (8 x 16), $9005=$FC, $9002=$80|16, $9003=$1B.  Origin is the KERNAL default
  +6 / -6 (PAL 18/32, NTSC 11/19).  Each cell is drawn from the scene with one colour on black: white where the man is, green
  where the spider is, otherwise the highest colour present that is not the room colour or blue, then the room colour, then 4.
  Highest-first gives double-height text its shadow colour, which the BBC draws last.
- VIC-20 status: squeezed into 16 columns by `status_col`; six-digit scores drop the zeros prefix.
- Sound: C64 SID with the listing's two envelopes.  VIC: tone channels on alto ($900B) and soprano ($900C), noise on $900D; one
  volume, the loudest channel's.  Measured in xvic: f = clock / (D * (127 - n)), D = 128 alto, 64 soprano.
- Timing: both machines count 50 Hz ticks for TIME (C64 from the raster, VIC from VIA2 T1); PAL / NTSC detected at start.
  Idle main-loop pass about 68 ms on both.
- Tests: C64 frame counts do not carry to the VIC (room draws take different time), so the VIC scripts wait on `until` labels.

## Open

- Not tested on real hardware.
- `make zip` builds only the C64 zip; a VIC-20 zip target is not written yet.
- The +8K VIC-20 version (rewritten wall tests) is Peter's call.
