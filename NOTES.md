# The Tombs of Tutankhamen - C64 and VIC-20 ports: notes

Working notes (what was decided and why, what is open).  User-facing text is in README.md; release history in CHANGELOG.md.

## Layout

| | |
|---|---|
| `src/` | C64: `main.s` (the game, with its two envelopes), `gfx.s`, `c64.s`, `c64.inc`, `render_c64.s`, `data.inc` (the game's tables, from the listing), `c64.cfg`; SOUND / ENVELOPE on the SID is rad-tools `c64/bbcsnd.s` with `c64/bbcsnd_pitch.inc`; VIC-20: `tut20.s` (the whole game), `vdata.inc` (its tables, the rooms packed), `vic20u.cfg`, `tut20boot.s` and `tut20boot.cfg` (the first file) |
| `tests/vice/` | headless VICE checks (`make test`, rad-tools `c64/vice_check.py`) |
| `build/` | everything made (ignored) |

The build is the Makefile alone: ca65 and ld65, and rad-tools `c64/d64.py` for the disk images.  The original listing is not kept
(https://www.bbcmicro.co.uk/game.php?id=486); the tables in `data.inc` and `vdata.inc` were taken from it once and are kept as source.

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
- VIC-20 (Dec 15-16): first a +24K version on the C64's shared logic (the scene copy alone was 12.5K).  Peter: "No need to
  keep internal logic.  We can rework to save ram", so `tut20.s` is a separate program for the unexpanded VIC: bricks and ladders
  from the room records (bit n of a row byte = column n; a ladder is a non-brick block in columns 1-6 with no brick above or
  below, none in room 17), the spider's touch by box overlap.  Man x is room-relative pixels (m = C64 mpx - 16), y = mrow - 8.
- VIC-20 screen: 16 x 26 characters of 8 x 8, screen $1E00, characters $1C00 ($9005=$FF; codes 128-255 are the ROM font, used
  for text).  Characters 0-8 static (bricks, ladders, icons), 9-34 slots for the hole, fallen boulder, door, key, crown, man and
  spider, drawn by one routine (`ov_core`) that ORs a shifted shape over what is below (the hole ANDs away the middle first);
  35+ the game-over letters, 9+ the title and congratulations letters.
- VIC-20 memory (`vic20u.cfg`): TUT.CODE loads at $1001-$1FF2, all of RAM.  INIT runs from the screen's space at $1E00 and
  copies the parts that run low (input $0290, new room and pause $0334, sound $0100, pitch table zero page) out of the screen's
  and characters' space; the title runs once from characters 47-63.  About 70 bytes are left, in several pieces.
  The screen's space is overwritten by BASIC's READY. and the RUN typed after it, so TUT.CODE is loaded by the first file
  (`tut20boot.s`) from a program: no messages, no cursor, the same device, then a jump to $1E00.
- VIC-20 sound: alto and soprano from a pitch table (BBC pitch to register value, PAL; INIT scales it for NTSC), noise direct.
- Sound: C64 SID with the listing's two envelopes.  VIC: tone channels on alto ($900B) and soprano ($900C), noise on $900D; one
  volume, the loudest channel's.  Measured in xvic: f = clock / (D * (127 - n)), D = 128 alto, 64 soprano.
- Timing: both machines count 50 Hz ticks for TIME (C64 from the raster, VIC from VIA2 T1); PAL / NTSC detected at start.
  Idle main-loop pass about 68 ms on both.
- Tests: the VIC scripts boot the .d64 (the two-file load, as a user does) and wait on `until` labels.

## Open

- Not tested on real hardware.
- `make zip` builds the C64 and the VIC-20 zip (each the disk image and README.md); a release ships both.
- The VIC-20 tape load (two files) is not tested.
