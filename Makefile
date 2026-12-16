# The Tombs of Tutankhamen - BBC Micro original and C64 port.   `make help` lists the targets.   (from rad-tools/templates/bbc2c64)
#
# src/   the C64 port (ca65 / ld65), built into build/c64;  the original listing is not kept: put it in bbc/TUTAN.bas for `make data` and the BBC reference disc
# tools/ build tools and test helpers; the shared modules are stand-ins that find rad-tools (RAD_TOOLS in tools.cfg, or a tools/rad-tools folder beside the ports)
# tests/ headless tests on rad-tools' C64 machine (no emulator)
-include tools.cfg
tilde = $(patsubst ~%,$(HOME)%,$(1))
ifneq ($(strip $(CC65_HOME)),)
CC65_HOME := $(call tilde,$(CC65_HOME))
export CC65_HOME
CA65 ?= $(CC65_HOME)/bin/ca65
LD65 ?= $(CC65_HOME)/bin/ld65
endif
CA65   ?= ca65
LD65   ?= ld65
override CA65 := $(call tilde,$(CA65))
override LD65 := $(call tilde,$(LD65))
PYTHON ?= python3
X64SC  ?= x64sc
RAD_TOOLS ?= $(firstword $(wildcard ../tools/rad-tools ../../tools/rad-tools ../../../tools/rad-tools ../rad-tools))
override RAD_TOOLS := $(call tilde,$(RAD_TOOLS))

B   := build/c64
PRG := $(B)/game.prg
D64 := $(B)/game.d64
ZIP := $(B)/Tutankhamen-C64.zip
OBJS := $(B)/main.o $(B)/timing.o

.PHONY: all help c64 d64 zip run test clean vic20 run-vic20 vice data
all: d64 vic20

help:
	@echo "make c64        $(PRG)"
	@echo "make d64        $(D64): the 1541 disk image (rad-tools c64/d64.py)"
	@echo "make zip        $(ZIP): the disk image, the game-only PRG and README.md"
	@echo "make run        start it in VICE (make run MODEL=ntsc for NTSC)"
	@echo "make vic20      $(VD64): the VIC-20 version (no expansion)"
	@echo "make run-vic20  start that in xvic (MODEL=ntsc for NTSC)"
	@echo "make vice       the headless VICE checks (tests/vice)"
	@echo "make test       the headless tests (tests/)"
	@printf '%b\n' "$(RELEASE_HELP)"
	@echo "make clean      remove build/"

c64: $(PRG)
$(PRG): $(OBJS) src/c64.cfg
	$(LD65) -C src/c64.cfg -m $(B)/game.map -Ln $(B)/game.lbl -o $@ $(OBJS)

# src/data.inc holds the game's tables; `make data` makes it again from the original listing, put in bbc/TUTAN.bas
# (from https://www.bbcmicro.co.uk/game.php?id=486; not kept in this repository)
data: tools/make_data.py tools/rooms.py bbc/TUTAN.bas
	$(PYTHON) -I tools/make_data.py src/data.inc

$(B)/main.o: src/main.s src/gfx.s src/snd.s src/c64.s src/c64.inc src/render_c64.s src/data.inc
	@mkdir -p $(B)
	$(CA65) -g -I src -I $(B) -o $@ $<

$(B)/%.o: src/%.s
	@mkdir -p $(B)
	$(CA65) -g -I src -o $@ $<
# the kit: rad-tools c64/timing.s (PAL / NTSC detection and the 50 Hz pacing); add sid.s, loader/kload.s ... the same way
$(B)/timing.o: $(RAD_TOOLS)/c64/timing.s
	@mkdir -p $(B)
	$(CA65) -g -o $@ $<

# the VIC-20 (unexpanded): src/tut20.s, its own program (the rooms drawn from their data), as TUT.CODE, and
# src/tut20boot.s, the first file (TUTANKHAMEN), which loads it with nothing printed on its screen and starts it
VB    := build/vic20
VPRG  := $(VB)/game.prg
VBOOT := $(VB)/boot.prg
VD64  := $(VB)/game.d64
vic20: $(VD64)
$(VB)/vdata.inc: tools/make_vic_data.py src/data.inc
	@mkdir -p $(VB)
	$(PYTHON) -I tools/make_vic_data.py $@
$(VB)/tut20.o: src/tut20.s $(VB)/vdata.inc
	$(CA65) -g -I $(VB) -o $@ $<
$(VPRG): $(VB)/tut20.o src/vic20u.cfg
	$(LD65) -C src/vic20u.cfg -m $(VB)/game.map -Ln $(VB)/game.lbl -o $@ $(VB)/tut20.o
$(VB)/boot.o: src/tut20boot.s
	@mkdir -p $(VB)
	$(CA65) -o $@ $<
$(VBOOT): $(VB)/boot.o src/tut20boot.cfg
	$(LD65) -C src/tut20boot.cfg -o $@ $(VB)/boot.o
$(VD64): $(VPRG) $(VBOOT) tools/make_d64.py
	$(PYTHON) -I tools/make_d64.py $(VPRG) $@ "The Tombs of Tutankhamen" TUTANKHAMEN=$(VBOOT) TUT.CODE=$(VPRG)
run-vic20: $(VD64)
	xvic $(if $(filter ntsc,$(MODEL)),-ntsc,-pal) -memory none -autostart $(VD64)

d64: $(D64)
$(D64): $(PRG) tools/make_d64.py
	$(PYTHON) -I tools/make_d64.py $(PRG) $@ "The Tombs of Tutankhamen"

zip: $(ZIP)
$(ZIP): $(PRG) $(D64) README.md
	@d=$$(mktemp -d $(B)/zip.XXXXXX) && cp $(D64) $$d/Tutankhamen-C64.d64 && cp $(PRG) $$d/Tutankhamen-C64-game-only.prg && cp README.md $$d/ && \
	  (cd $$d && zip -q new.zip Tutankhamen-C64.d64 Tutankhamen-C64-game-only.prg README.md) && mv -f $$d/new.zip $@
	@unzip -l $@

run: $(D64)
	$(X64SC) $(if $(filter ntsc,$(MODEL)),-ntsc,-pal) -autostart $(D64)

test: $(PRG)
	$(PYTHON) -I tests/test_smoke.py $(B)

# VICE with no window: every script in tests/vice (title, room 3, a key, a crown, the boulder, deaths and GAME OVER, the .d64 boot)
vice: $(D64) $(VD64)
	@for t in tests/vice/*.vck; do $(PYTHON) $(RAD_TOOLS)/c64/vice_check.py $$t || exit 1; done

# --- releases: rad-tools release.mk (make release, make publish TAG=vX.Y.Z, make check-release) ---
RELEASE_NAME := Tutankhamen-C64
RELEASE_ZIPS  = $(ZIP)
RELEASE_BUILD_CMD = $(MAKE) -B zip
-include $(RAD_TOOLS)/mk/port.mk
ifndef RAD_PORT_MK
release publish check-release:
	@echo "$@: needs rad-tools (RAD_TOOLS=/path/to/rad-tools in tools.cfg, or a tools/rad-tools folder beside the ports)" >&2; exit 1
endif

clean:
	rm -rf build
