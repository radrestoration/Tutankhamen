# The Tombs of Tutankhamen

**The Tombs of Tutankhamen** for the **Commodore 64**, ported from the BBC Micro type-in (Beebug magazine, 1986, by Jonathan
Temple). There is also a version for the **unexpanded VIC-20**.

This is an AI port using Claude by Rad Restoration - contact@radrestoration.com.

Tested in VICE (C64 and VIC-20, PAL and NTSC). It has not been tested on real hardware.

<p align="center">
  <img src="screenshots/c64-title.png" alt="The title screen, C64" width="30%">
  <img src="screenshots/c64-room3.png" alt="The first room, C64" width="30%">
  <img src="screenshots/c64-escaped.png" alt="Escaped, C64" width="30%">
</p>
<p align="center">
  <img src="screenshots/vic20-title.png" alt="The title screen, VIC-20" width="30%">
  <img src="screenshots/vic20-room3.png" alt="The first room, VIC-20" width="30%">
  <img src="screenshots/vic20-game-over.png" alt="Game over, VIC-20" width="30%">
</p>

## Copyright and Ownership

Like many BBC Micro games, this software is considered abandonware, and the copyright status is unclear.

This work was based upon: BBC BASIC type-in, Beebug vol. 5 no. 5 (October 1986)

For more on the original, see here: (https://www.bbcmicro.co.uk/game.php?id=486)

## Download

`make zip` builds the C64 release zip (see Building). Published releases are available on
[GitHub Releases](https://github.com/radrestoration/Tutankhamen/releases).

## Port Notes

Both are written in 6502 assembly. The C64 game (`src/main.s`) follows the BASIC listing procedure by procedure. The original decides
where the man can walk and climb by reading the screen back (`POINT`), so the C64 game keeps a copy of the BBC's MODE 2 screen in its
own 16 colours and draws its picture from it. The game logic is the original's, quirks included: a key is picked up (and
scored) again on every pass while the man stands on it, and a score of six digits shows the five extra zeros the BBC's `LEFT$` gives it.

### Commodore 64

 - Graphics: the multicolour bitmap, which has the same 160 pixel width as MODE 2. The man and the spider are sprites. Where a 4 x 8
   cell holds more than the C64's three colours, the fourth takes the third's colour.
 - The two status lines (SCORE and KEYS) are one line without their labels, so the room keeps its 24 rows.
 - The GAME OVER window hides the man or spider if either overlaps it at all (the BBC wipes only the part inside).
 - Sound: the BBC's two tone channels and noise channel are the SID's three voices, with the listing's two envelopes.
 - The original stops with an error if it looks for a key in a room that has none; the port carries on.

### VIC-20

Runs on an unexpanded VIC-20 (3.5K). To fit, it is its own program, not the C64 port's: walls, ladders and the spider's touch
are worked out from the room data instead of read back from a copy of the BBC's screen, and the rooms are drawn in characters.
It plays the same rooms, keys, doors, crowns, boulders and spider paths, and scores the same, with these differences:

 - Graphics: 16 x 26 characters of 8 x 8, 128 x 208 pixels, one VIC pixel for each MODE 2 pixel of the room (the BBC's text
   columns 2 to 17, the only ones the game draws in). A character has one colour on black, so where the man or the spider stands
   the bricks behind take his colour. The big letters are the VIC's own, doubled in height.
 - A key scores 250 once; the original scores it again each pass the man stands on it.
 - The time bonus is counted up after the escape, which takes a second or two.
 - Sound: the BBC's tone channels are the VIC's alto and soprano voices, the noise channel its noise voice; one volume for all
   three, the loudest channel's. Pitches are the nearest the VIC can play.
 - The disk has two files: TUTANKHAMEN, a BASIC line that loads and starts TUT.CODE. The game fills the VIC's memory, its screen
   included, so it cannot be loaded and RUN itself: the READY. and RUN that BASIC prints would land in the middle of it.
 - Otherwise as the C64 port.

## Running

C64, with VICE (`x64sc`): `make run` (PAL), `make run MODEL=ntsc`. Or load the disk image yourself (`LOAD"TUTANKHAMEN",8,1`, `RUN`).

VIC-20, with VICE (`xvic`), no expansion: `make run-vic20`, `make run-vic20 MODEL=ntsc`. Or load `build/vic20/tutankhamen.d64` yourself
(`LOAD"TUTANKHAMEN",8`, `RUN`). From tape, put TUTANKHAMEN first and TUT.CODE straight after it (not tested).

Both detect PAL and NTSC themselves.

### Controls

| | keyboard | joystick |
|---|---|---|
| left / right | Z / X | left / right |
| up / down | `*` or `'` / `/` | up / down |
| start, continue | SPACE | fire |
| pause | P | |

While paused: Q sound off, S sound on, R start the room again (a life is lost), C carry on.

The joystick is in port 2 on the C64, and in the VIC-20's one joystick port.

In VICE with its default (symbolic) keymap, type the symbols: `*`, `'` and `/`. With the positional keymap on a US keyboard, up is
`]` or `'` and down is `/`. In either keymap the joystick works once VICE maps one to port 2 (C64) or the VIC-20's port.

## Building

You need cc65 (`ca65`, `ld65`), Python 3 and [rad-tools](https://github.com/radrestoration/rad-tools), which writes the disk
images. Copy `tools.cfg.tmpl` to `tools.cfg` if cc65 is not on your path, and point `RAD_TOOLS` at the rad-tools folder if it is not
beside the ports.

    make          build/c64/tutankhamen.prg, tutankhamen.d64 and build/vic20/tutankhamen.prg, tutankhamen.d64
    make zip      the C64 release zip
    make test     the headless checks in VICE (C64 and VIC-20)
    make help
