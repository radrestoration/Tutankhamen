# The Tombs of Tutankhamen for the Commodore 64, and for the unexpanded VIC-20.   `make help` lists the targets.
#
# src/          the C64 game (main.s and what it includes), ca65 / ld65, built into build/c64
# src/tut20*    the VIC-20 game, its own program, built into build/vic20
# tests/vice/   headless VICE checks (rad-tools c64/vice_check.py)
# The original is the BBC BASIC type-in at https://www.bbcmicro.co.uk/game.php?id=486; it is not kept here.
-include tools.cfg
tilde = $(patsubst ~%,$(HOME)%,$(1))
RAD_TOOLS ?= $(firstword $(wildcard ../tools/rad-tools ../../tools/rad-tools ../../../tools/rad-tools ../rad-tools))
override RAD_TOOLS := $(call tilde,$(RAD_TOOLS))
RAD_C64 := $(RAD_TOOLS)/c64
ifneq ($(strip $(CC65_HOME)),)
CC65_HOME := $(call tilde,$(CC65_HOME))
export CC65_HOME
CA65   ?= $(CC65_HOME)/bin/ca65
LD65   ?= $(CC65_HOME)/bin/ld65
endif
CA65   ?= ca65
LD65   ?= ld65
override CA65 := $(call tilde,$(CA65))
override LD65 := $(call tilde,$(LD65))
PYTHON ?= python3
X64SC  ?= x64sc
XVIC   ?= xvic

B    := build/c64
PRG  := $(B)/tutankhamen.prg
D64  := $(B)/tutankhamen.d64
ZIP  := $(B)/Tutankhamen-C64.zip
VZIP := build/vic20/Tutankhamen-VIC20.zip
OBJS := $(B)/main.o $(B)/timing.o

VB    := build/vic20
VPRG  := $(VB)/tutankhamen.prg
VBOOT := $(VB)/boot.prg
VD64  := $(VB)/tutankhamen.d64

.PHONY: all help c64 d64 zip run vic20 run-vic20 test clean
all: d64 vic20

help:
	@echo "make            both disk images"
	@echo "make c64        $(PRG)"
	@echo "make d64        $(D64): the C64 disk image"
	@echo "make zip        $(ZIP) and $(VZIP): each the disk image and README.md"
	@echo "make run        start the C64 game in VICE (make run MODEL=ntsc for NTSC)"
	@echo "make vic20      $(VD64): the VIC-20 disk image (no memory expansion)"
	@echo "make run-vic20  start that in xvic (MODEL=ntsc for NTSC)"
	@echo "make test       the headless VICE checks (tests/vice)"
	@printf '%b\n' "$(RELEASE_HELP)"
	@echo "make clean      remove build/"

# --- C64 ---
c64: $(PRG)
$(PRG): $(OBJS) src/c64.cfg
	$(LD65) -C src/c64.cfg -m $(B)/tutankhamen.map -Ln $(B)/tutankhamen.lbl -o $@ $(OBJS)

# rad-tools c64/bbcsnd.s and bbcsnd_pitch.inc: the BBC's SOUND and ENVELOPE on the SID, included by main.s and data.inc
$(B)/main.o: src/main.s src/gfx.s src/c64.s src/c64.inc src/render_c64.s src/data.inc $(RAD_C64)/bbcsnd.s $(RAD_C64)/bbcsnd_pitch.inc
	@mkdir -p $(B)
	$(CA65) -g -I src -I $(RAD_C64) -o $@ $<
# rad-tools c64/timing.s: PAL / NTSC detection and the 50 Hz pacing
$(B)/timing.o: $(RAD_TOOLS)/c64/timing.s
	@mkdir -p $(B)
	$(CA65) -g -o $@ $<

d64: $(D64)
$(D64): $(PRG)
	$(RAD_D64) $@ "the tombs of tut,01" $(PRG) tutankhamen

zip: $(ZIP) $(VZIP)
$(ZIP): $(D64) README.md
	@d=$$(mktemp -d $(B)/zip.XXXXXX) && cp $(D64) $$d/Tutankhamen-C64.d64 && cp README.md $$d/ && \
	  (cd $$d && zip -q new.zip Tutankhamen-C64.d64 README.md) && mv -f $$d/new.zip $@
	@unzip -l $@
$(VZIP): $(VD64) README.md
	@d=$$(mktemp -d $(VB)/zip.XXXXXX) && cp $(VD64) $$d/Tutankhamen-VIC20.d64 && cp README.md $$d/ && \
	  (cd $$d && zip -q new.zip Tutankhamen-VIC20.d64 README.md) && mv -f $$d/new.zip $@
	@unzip -l $@

run: $(D64)
	$(X64SC) $(if $(filter ntsc,$(MODEL)),-ntsc,-pal) -autostart $(D64)

# --- VIC-20 (unexpanded): src/tut20.s is the game, loaded as TUT.CODE by src/tut20boot.s, the first file (TUTANKHAMEN) ---
vic20: $(VD64)
$(VB)/tut20.o: src/tut20.s src/vdata.inc
	@mkdir -p $(VB)
	$(CA65) -g -I src -o $@ $<
$(VPRG): $(VB)/tut20.o src/vic20u.cfg
	$(LD65) -C src/vic20u.cfg -m $(VB)/tutankhamen.map -Ln $(VB)/tutankhamen.lbl -o $@ $<
$(VB)/boot.o: src/tut20boot.s
	@mkdir -p $(VB)
	$(CA65) -o $@ $<
$(VBOOT): $(VB)/boot.o src/tut20boot.cfg
	$(LD65) -C src/tut20boot.cfg -o $@ $<
$(VD64): $(VPRG) $(VBOOT)
	$(RAD_D64) $@ "the tombs of tut,01" $(VBOOT) tutankhamen $(VPRG) tut.code

run-vic20: $(VD64)
	$(XVIC) $(if $(filter ntsc,$(MODEL)),-ntsc,-pal) -memory none -autostart $(VD64)

# --- tests: VICE with no window (title, room 3, a key, a crown, the boulder, deaths and GAME OVER, escaping, the disk boot) ---
test: $(D64) $(VD64)
	@for t in tests/vice/*.vck; do $(PYTHON) $(RAD_TOOLS)/c64/vice_check.py $$t || exit 1; done

# --- releases: rad-tools release.mk (make release, make publish TAG=vX.Y.Z, make check-release) ---
RELEASE_NAME := Tutankhamen-C64
RELEASE_ZIPS  = $(ZIP) $(VZIP)
RELEASE_BUILD_CMD = $(MAKE) -B zip
-include $(RAD_TOOLS)/mk/port.mk
ifndef RAD_PORT_MK
release publish check-release:
	@echo "$@: needs rad-tools (RAD_TOOLS=/path/to/rad-tools in tools.cfg, or a tools/rad-tools folder beside the ports)" >&2; exit 1
endif
RAD_D64 ?= $(error the disk images need rad-tools c64/d64.py (RAD_TOOLS=/path/to/rad-tools in tools.cfg))

clean:
	rm -rf build
