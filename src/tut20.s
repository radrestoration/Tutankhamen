; The Tombs of Tutankhamen - VIC-20, unexpanded.
;
; Not the C64 port's code: this version is rebuilt on the original's blocks instead of a copy of its screen, so it fits the
; VIC-20's own 3.5K.  A room is 8 x 12 blocks of 16 x 16 pixels; a block is 2 x 2 characters of a 16 x 26 character screen.
; Positions are pixels from the room's top left: the man is m (x, 4-pixel steps), my (y, 8-pixel steps); the spider sx, sy.
; Walls, ladders, keys, doors, boulders and crowns are worked out from the room data where the original read its screen
; (POINT); the line numbers of the original are noted beside each part.  The man and the spider are drawn into characters of
; their own over whatever is under them, and the cells under them are put back.  Text uses the VIC's character ROM, which the
; screen reaches as characters 128-255 when the character base is $1C00.
;
; Memory (vic20u.cfg): the program loads at $1001-$1FF2 (TUT.CODE, loaded and started at $1E00 by tut20boot.s);
; $1C00-$1DFF characters 0-63; $1E00-$1F9F the screen; parts copied to $0100, $0290 and $0334 and zero page at start;
; zero page and $0200-$028F the variables.

SCREEN  = $1E00
COLRAM  = $9600
CHARS   = $1C00
ROMCH   = $8000
S1      = SCREEN + 256          ; rows 16-25
C1      = COLRAM + 256

; characters: 0-8 fixed, 9-24 objects drawn into a block, 25-34 the man and the spider, 35-63 big letters (9-63 when there
; is no room on the screen)
C_BLANK = 0
C_BTOP  = 1
C_BBL   = 2
C_BBR   = 3
C_LADL  = 4
C_LADR  = 5
C_IMAN  = 6
C_IKEY  = 7
C_ICRN  = 8
S_HOLE  = 9
S_FALL  = 13
S_DOOR  = 17
S_KEY   = 21
S_CROWN = 23
S_MAN   = 25
S_SPI   = 29
T_GAME  = 35
T_FREE  = 9

BLACK   = 0
WHITE   = 1
RED     = 2
CYAN    = 3
PURPLE  = 4
GREEN   = 5
BLUE    = 6
YELLOW  = 7

LOOP_MS = 68                    ; one pass of the original's main loop (REPEAT PROCman:PROCspider), timed in beebjit

; inputs (input)
I_LEFT  = 0
I_RIGHT = 1
I_UP    = 2
I_DOWN  = 3
I_FIRE  = 4
I_P     = 5
I_Q     = 6
I_S     = 7
I_C     = 8
I_R     = 9
I_UP2   = 10                    ; ; and 7: up as well, for '

; sounds (play)
SN_STEP = 0
SN_CLIMB = 5
SN_KEY  = 10
SN_CROWN = 15
SN_FALL = 20
SN_DEATH = 25


.zeropage
test_at: .res 3                 ; tests only: room, m, my to start in (poked while the title waits); kept first
vP:     .res 1                  ; P% the room (1-17)
vG:     .res 1                  ; G%
vZ:     .res 1                  ; Z% lives
vE:     .res 1                  ; E% 1 killed, 2 escaped
vF:     .res 1                  ; F% the man is under a boulder
m:      .res 1                  ; the man: x (signed), y, top and bottom characters (232-241)
my:     .res 1
vV:     .res 1
vW:     .res 1
om:     .res 1                  ; at the start of the pass (A% B% C% D%)
omy:    .res 1
oV:     .res 1
oW:     .res 1
sx:     .res 1                  ; the spider: place, step, ends of its path
sy:     .res 1
sdx:    .res 1
sdy:    .res 1
sx0:    .res 1
sy0:    .res 1
sx1:    .res 1
sy1:    .res 1
rcol:   .res 1                  ; this room: colour, record, objects (block numbers, $FF none)
rptr:   .res 2
holeblk: .res 1                 ; the blocks with objects, in this order: hole, fallen boulder, door, key, crown
fallblk: .res 1
doorblk: .res 1
keyblk: .res 1
crownblk: .res 1
doorcol: .res 1
keyl:   .res 1
fallen: .res 1
okind:  .res 1
omode:  .res 1                  ; $FF: the hole (keeps only the outer half of each cell)
cm:     .res 1
kgot:   .res 5                  ; K%(L%,3)
dclosed: .res 5                 ; D%(L%,3)
rfall:  .res 16                 ; R%(L%,2)
ctaken: .res 16                 ; C%(L%,2)
vS:     .res 3                  ; S% the score, BCD, high byte first
vH:     .res 1                  ; H% crowns
time:   .res 3                  ; TIME, centiseconds
clock:  .res 1
pace:   .res 1
ntsc:   .res 1
mute:   .res 1
tptr:   .res 1                  ; big letters: the next free character
t0:     .res 1
t1:     .res 1
t2:     .res 1
t3:     .res 1
t4:     .res 1
t5:     .res 1
dir:    .res 1
p0:     .res 2
p1:     .res 2
p2:     .res 2
p3:     .res 2
sp:     .res 2
num:    .res 3
bcd:    .res 3                  ; high byte first
bblk:   .res 1                  ; drawing a block
ccol:   .res 1
cshape: .res 2
ovn:    .res 3                  ; overlays: cells drawn (man, spider)
ox:     .res 1
oy:     .res 1
ow:     .res 1
oh:     .res 1
oc:     .res 1
os:     .res 1
okeep:  .res 1
ovw:    .res 1
st2:    .res 1
ocols:  .res 1
orows:  .res 1
v_on:   .res 3                  ; sound: 0 noise, 1 alto, 2 soprano
v_amp:  .res 3
v_dur:  .res 3
v_env:  .res 3
v_tmr:  .res 3
v_val:  .res 3                  ; noise: the register value; alto, soprano: index into sop
st:     .res 1

.segment "BSS"
scratch: .res 72                ; an overlay's pixels: 3 columns of 24 rows
mshape: .res 16
bigmap  = scratch                ; big letters: screen code -> its top character (no overlays then)
ov_lo:  .res 14                 ; overlay cells: screen address, character, colour (man 0-3, spider 4-9, an object 10-13)
ov_hi:  .res 14
ov_ch:  .res 14
ov_co:  .res 14

.segment "LOADADDR"             ; no BASIC line: tut20boot.s loads this and jumps to start
        .word $1001

.segment "INIT"
start:
        sei
        cld
        ldx #$FF
        txs
        lda #0
        ldx #2
:       sta 0,x
        inx
        bne :-
:       sta $0200,x
        inx
        bne :-
        lda $EDE4               ; the KERNAL's screen origin: 12 PAL, 5 NTSC
        cmp #12
        beq :+
        dec ntsc
:       ldx #0
        bit ntsc
        bpl :+
        ldx #4
:       lda vregs,x             ; origin, t1 latch
        sta $9000
        lda vregs+1,x
        sta $9001
        lda vregs+2,x
        sta $9124
        lda vregs+3,x
        sta $9125
        ldx #3                  ; 16 x 26 characters of 8 x 8, screen $1E00, characters $1C00 (128-255: the ROM)
:       lda vic2,x
        sta $9002,x
        dex
        bpl :-
        lda #$08                ; black border and background
        sta $900F
        ldx #0                  ; the parts that run elsewhere: copied from where they were loaded
@blk:   lda reloc,x
        sta p0
        lda reloc+1,x
        sta p0+1
        lda reloc+2,x
        sta p1
        lda reloc+3,x
        sta p1+1
        ldy reloc+4,x
        beq @done
:       dey
        lda (p0),y
        sta (p1),y
        tya
        bne :-
        txa
        clc
        adc #5
        tax
        bne @blk
@done:
        bit ntsc                ; NTSC: 127 - n scaled by 1022727 / 1108405 (0.922 ~ 1 - 1/16 - 1/64)
        bpl @pal
        ldx #(SOPN - 1)
:       lda #127
        sec
        sbc sop,x
        sta t0
        lsr
        lsr
        lsr
        lsr
        sta t1
        lsr
        lsr
        clc
        adc t1
        sta t1
        lda t0
        sec
        sbc t1
        sta t0
        lda #127
        sec
        sbc t0
        sta sop,x
        dex
        bpl :-
@pal:   lda #<irq
        sta $0314
        lda #>irq
        sta $0315
        lda #<nmi
        sta $0318
        lda #>nmi
        sta $0319
        lda #$7F
        sta $911E               ; VIA 1: no interrupts
        sta $912E               ; VIA 2: only timer 1, 50 Hz, free running
        sta $9122               ; port B bit 7 an input: the joystick's right
        lda #$40
        sta $912B
        lda #$C0
        sta $912E
        cli
        jmp main

; where each part is loaded, where it runs, its length
.macro RELOC seg
        .import .ident(.concat("__", seg, "_LOAD__")), .ident(.concat("__", seg, "_RUN__")), .ident(.concat("__", seg, "_SIZE__"))
        .word .ident(.concat("__", seg, "_LOAD__")), .ident(.concat("__", seg, "_RUN__"))
        .byte <.ident(.concat("__", seg, "_SIZE__"))
.endmacro
; PAL, NTSC: origin (the KERNAL's +6 across for 16 columns, -6 down for 26 rows), the 50 Hz timer
vregs:  .byte 18, 32, <(1108405 / 50 - 2), >(1108405 / 50 - 2)
        .byte 11, 19, <(1022727 / 50 - 2), >(1022727 / 50 - 2)
vic2:   .byte $90, $34, 0, $FF  ; $9002-$9005

reloc:  RELOC "LOWA"
        RELOC "LOWB"
        RELOC "LOWC"
        RELOC "ZPD"
        .byte 0, 0, 0, 0, 0

.code
main:   jsr title
game:   jsr setvars             ; 170
life:   jsr reset               ; 190
        jsr screen              ; 200
loop:   jsr pace_wait
        jsr man                 ; 220
        lda vE
        cmp #2
        beq :+
        jsr spider              ; 230
        jsr redraw
:       lda vE
        beq loop                ; 240
        cmp #1
        bne @esc
        jsr killed              ; 250
        lda vZ
        bne life                ; 260
        jsr gameover
        jmp game
@esc:   jsr congrats
        jmp game

; ---------------------------------------------------------------------------------------------------------------------------
irq:    cld                     ; the score's BCD sums may be interrupted
        lda $9124               ; a 50 Hz tick: 2 centiseconds
        lda time
        clc
        adc #2
        sta time
        bcc :+
        inc time+1
        bne :+
        inc time+2
:       inc clock
        inc clock
        lda pace
        clc
        adc #20
        bcc :+
        lda #$FF
:       sta pace
        jsr snd_tick
        pla
        tay
        pla
        tax
        pla
nmi:    rti

pace_wait:
:       lda pace
        cmp #LOOP_MS
        bcc :-
        sei
        lda pace
        sbc #LOOP_MS
        cmp #LOOP_MS
        bcc :+
        lda #0                  ; behind (a room was drawn): no catching up
:       sta pace
        cli
        rts

; wait A centiseconds
delay:  sta t0
        lda clock
        sta t1
:       lda clock
        sec
        sbc t1
        cmp t0
        bcc :-
        rts

; ---------------------------------------------------------------------------------------------------------------------------
.segment "LOWC"
; input X: A <> 0 if pressed (a key, or the joystick)
input:  lda keycol,x
        sta $9120
        lda $9121
        eor #$FF
        and keyrow,x
        bne @out
        lda joybit,x
        beq @out
        bmi @right
        sta t5
        lda $9111
        eor #$FF
        and t5
@out:   rts
@right: lda $9120
        eor #$FF
        and #$80
        rts

;             left right  up   down fire  P    Q    S    C    R    up   up
;              Z    X     *    /   SPACE                            ;    7
keycol: .byte $EF, $F7, $FD, $F7, $EF, $FD, $BF, $DF, $EF, $FD, $FB, $FE
keyrow: .byte $02, $04, $40, $40, $01, $20, $01, $02, $04, $04, $40, $08
joybit: .byte $10, $80, $04, $08, $20, 0, 0, 0, 0, 0, 0, 0

; a fresh press of SPACE (or fire)
wait_space:
:       ldx #I_FIRE
        jsr input
        bne :-
:       ldx #I_FIRE
        jsr input
        beq :-
        rts
.code

; ---------------------------------------------------------------------------------------------------------------------------
; PROCsetvars (2070)
setvars:
        lda #3
        sta vZ
        ldx #(time + 3 - kgot - 1)
        lda #0
        sei
:       sta kgot,x              ; kgot dclosed rfall ctaken vS vH time
        dex
        bpl :-
        cli
        ldx #4
        lda #1
:       sta dclosed,x
        dex
        bpl :-
        rts

; PROCreset (1780)
reset:  lda #3
        sta vP
        lda #2
        sta vG
        lda #68                 ; X% = 672, Y% = 412
        sta m
        lda #144
        sta my
        lda #232
        sta vV
        lda #234
        sta vW
        lda #0
        sta vF
        ldx #15
:       sta rfall,x
        dex
        bpl :-
        lda test_at
        beq :+
        sta vP
        lda test_at+1
        sta m
        lda test_at+2
        sta my
:       rts

; PROCkilled (1730)
killed: dec vZ
        ldy #SN_DEATH
        jsr play
        lda #36                 ; FOR N%=1 TO 2000:NEXT
        jmp delay

; ---------------------------------------------------------------------------------------------------------------------------
; PROCman (1000)
man:    ldx #3
:       lda m,x
        sta om,x
        dex
        bpl :-
        ldx #I_P                ; 1020
        jsr input
        beq :+
        jsr pause
:       lda vF                  ; 1030: the man has left the place under the boulder: it falls
        beq @left
        lda m
        and #7
        cmp #4
        bne @left
        jsr under
        bcs @left
        jsr fall
@left:  ldx #3                  ; 1040-1080: down, up, right, left
@dir:   stx dir
        jsr input
        bne @hit
        cpx #I_UP               ; up also on ' (VICE's symbolic keymap sends SHIFT and 7, its positional keymap ;)
        bne @nx
        ldx #I_UP2
        jsr input
        bne @hit
        inx
        jsr input
        beq @nx
@hit:   ldx dir
        cpx #I_UP
        bcs @ud
        lda my                  ; across: only on a block's floor, if the pixel beyond his feet is empty or ladder
        and #15
        bne @nx
        lda m
        clc
        adc probe,x
        bmi @go                 ; out of the room
        jsr passable
        bcc @nx
@go:    ldx dir
        lda m
        clc
        adc step,x
        sta m
        lda wv,x
        ldy ww,x
        jsr wstep
        jmp @nx
@ud:    lda m                   ; up and down: in a ladder's column, onto a ladder
        and #15
        cmp #4
        bne @nx
        lda my
        clc
        adc probe,x
        cmp #192                ; above the top or below the bottom
        bcs @nx
        jsr ladder_at
        bcc @nx
        ldx dir
        lda my
        clc
        adc step,x
        sta my
        jsr cstep
@nx:    ldx dir
        dex
        bpl @dir
@take:  jsr here                ; 1090: a key
        bcc @under
        cmp keyblk
        bne :+
        pha
        jsr getkey
        pla
:       cmp crownblk            ; 1100: a crown
        bne @under
        jsr getcrown
@under: jsr under               ; 1110: under a boulder
        bcc :+
        lda #1
        sta vF
:       lda m                   ; 1120: out of the room
        bmi @new
        cmp #121
        bcs @new
        lda my
        cmp #8
        bcc @new
        cmp #169
        bcs @new
        rts
@new:   jmp new

; a step left or right: A, Y = the man's characters for a first step that way
probe:  .byte <-1, 8, <-2, 17     ; left right up down: where to look
step:   .byte <-4, 4, <-8, 8
wv:     .byte 233, 232          ; left right: the top and first bottom
ww:     .byte 236, 234
wstep:  pha
        lda vW
        eor #1
        sta vW
        pla
        cmp vV
        beq :+
        sta vV
        sty vW
:       ldy #SN_STEP
        jmp play

cstep:  lda vW
        eor #1
        sta vW
        ldy #SN_CLIMB
        jsr play
        lda oV
        cmp #238
        beq :+
        lda #238
        sta vV
        lda #240
        sta vW
:       rts

; C set and A = the man's block if he stands in the middle of one, level with it
here:   lda m
        and #15
        cmp #4
        bne no
        lda my
        and #15
        bne no
        lda my
        lsr
        and #$78
        sta t5
        lda m
        lsr
        lsr
        lsr
        lsr
        ora t5
yes:    sec
        rts
no:     clc
        rts

; C set if the man stands right under a boulder still in its place (1110)
under:  lda fallen
        bne no
        jsr here
        bcc no
        sbc #8
        cmp holeblk
        beq yes
        bne no

; A = the pixel x beside the man's feet: C set if he may walk there (1040, 1050: POINT(...) MOD 15 = 0)
passable:
        sta t4
        lsr
        lsr
        lsr
        lsr
        sta t2                  ; column
        lda my
        lsr
        lsr
        lsr
        lsr
        sta t3                  ; row
        jsr brick
        bne no
        lda t3
        asl
        asl
        asl
        ora t2
        sta t2                  ; the block
        lda t4
        and #15
        cmp #4
        bcc yes
        cmp #12
        bcs yes
        lda t2                  ; the middle of a block with a door or a fallen boulder
        cmp doorblk
        beq no
        ldx fallen
        beq yes
        sec
        sbc #8
        cmp holeblk
        beq no
        bne yes

; Z clear if the block at column t2, row t3 (0-11) is brick
brick:  lda t3
        clc
        adc #9
        tay
        lda (rptr),y
        ldx t2
        and bitmask,x
        rts
bitmask: .byte 1, 2, 4, 8, 16, 32, 64, 128

; C set if the block at column t2, row t3 has a ladder (2560-2590: columns 1-6, empty, and so is the block below or above;
; outside the room counts as empty)
ladder: lda vP                  ; (none in room 17)
        cmp #17
        beq @no
        lda t2
        beq @no
        cmp #7
        bcs @no
        jsr brick
        bne @no
        lda t3
        beq @yes
        cmp #11
        beq @yes
        inc t3
        jsr brick
        php
        dec t3
        plp
        beq @yes
        dec t3
        jsr brick
        php
        inc t3
        plp
        beq @yes
@no:    clc
        rts
@yes:   sec
        rts

; C set if the block holding pixel row A, at the man's x, has a ladder (1060, 1070: POINT(...) = 15)
ladder_at:
        lsr
        lsr
        lsr
        lsr
        sta t3
        lda m
        lsr
        lsr
        lsr
        lsr
        sta t2
        jmp ladder

; PROCfall (1150)
fall:   lda #0
        sta vF
        lda #1
        sta fallen
        ldx vP
        sta rfall-1,x
        ldy #SN_FALL
        jsr play
        jsr ov_hide
        lda holeblk
        clc
        adc #8
        sta fallblk
        jsr draw_block
        lda holeblk
        jsr draw_block
        jmp ov_show

; PROCkey (1320)
getkey: ldx keyl
        lda #1
        sta kgot,x
        lda #0
        sta dclosed,x
        ldy #SN_KEY
        jsr play
        lda keyblk
        ldx #$FF
        stx keyblk
        jsr redraw_block
        lda #$02
        ldx #$50
        jmp score

; PROCcrown (1400)
getcrown:
        ldx vP
        lda #1
        sta ctaken-1,x
        ldy #SN_CROWN
        jsr play
        lda crownblk
        ldx #$FF
        stx crownblk
        jsr redraw_block
        inc vH
        lda #$01
        ldx #$00
        jmp score

redraw_block:
        pha
        jsr ov_hide
        pla
        jsr draw_block
        jmp ov_show

.segment "LOWA"
; PROCnew (1230)
new:    lda vF
        beq :+
        lda #0
        sta vF
        ldx vP
        lda #1
        sta rfall-1,x
:       lda m
        bmi @left
        cmp #121
        bcc @vert
        inc vP                  ; X% > 1088
        lda #0
        sta m
        beq @vert
@left:  dec vP                  ; X% < 128
        lda #120
        sta m
@vert:  lda my
        cmp #8
        bcs @down
        lda vG                  ; Y% > 956: P% = P% - (G%*2-2), G% = G% - 1
        asl
        sbc #1                  ; C clear: - 2
        sta t0
        lda vP
        sec
        sbc t0
        sta vP
        dec vG
        lda #168
        sta my
        bne @go
@down:  cmp #169
        bcc @go
        lda vG                  ; Y% < 316: P% = P% + G%*2, G% = G% + 1
        asl
        adc vP
        sta vP
        inc vG
        lda #8
        sta my
@go:    lda vP
        cmp #17
        bne :+
        lda #2
        sta vE
        rts
:       jmp screen

; PROCpause (1560)
pause:
:       ldx #I_P
        jsr input
        bne :-
        ldx #2
:       lda time,x
        sta num,x
        dex
        bpl :-
@loop:  ldx #I_Q
        jsr input
        beq :+
        lda #1
        sta mute
:       ldx #I_S
        jsr input
        beq :+
        lda #0
        sta mute
:       ldx #I_R
        jsr input
        beq :+
        lda #1
        sta vE
        bne @out
:       ldx #I_C
        jsr input
        beq @loop
@out:   sei
        ldx #2
:       lda num,x
        sta time,x
        dex
        bpl :-
        cli
        rts
.code

; ---------------------------------------------------------------------------------------------------------------------------
; PROCspider (1460)
spider: jsr collide
        lda sx
        clc
        adc sdx
        sta sx
        lda sy
        clc
        adc sdy
        sta sy
        ldx #0                  ; x, then y: at either end of its path it turns back
        jsr sturn
        inx
        jsr sturn
; 1470, 1530: IF ABS((R%+16)-Y%)<48 IF ABS((Q%+32)-X%)<96 E%=1
collide:
        lda my
        sec
        sbc sy
        clc
        adc #15
        cmp #23
        bcs :+
        lda sx
        sec
        sbc m
        clc
        adc #15
        cmp #23
        bcs :+
        lda #1
        sta vE
:       rts
sturn:  lda sdx,x
        beq :+
        lda sx,x
        cmp sx0,x
        beq @back
        cmp sx1,x
        bne :+
@back:  lda #0
        sec
        sbc sdx,x
        sta sdx,x
:       rts

; the end of a pass: the man (if he changed) and the spider drawn again, below the room's last line
redraw: lda ntsc
        and #<(115 - 128)
        clc
        adc #128
:       cmp $9004
        bne :-
        jsr sp_hide
        ldx #3
:       lda m,x
        cmp om,x
        bne @man
        dex
        bpl :-
        bmi @spi
@man:   jsr man_hide
        jsr man_show
@spi:   jmp sp_show

; ---------------------------------------------------------------------------------------------------------------------------
; the screen
cls:    ldx #0
        txa
:       sta SCREEN,x
        sta COLRAM,x
        cpx #<(416 - 256)
        bcs :+
        sta S1,x
        sta C1,x
:       inx
        bne :--
        sta ovn
        sta ovn+1
        lda #T_FREE
clrmap: sta tptr
        ldx #63
        lda #0
:       sta bigmap,x
        dex
        bpl :-
        rts

; PROCscreen (2410)
screen: jsr cls
        lda #T_GAME
        sta tptr
        ldx #s_score - strs      ; 2430
        ldy #<(24*16)
        jsr print
        ldx #s_keys - strs
        ldy #<(25*16)
        jsr print
        ldx vZ                  ; the lives left
        ldy #<(24*16+13)
:       dex
        beq :+
        lda #C_IMAN
        sta S1,y
        lda #WHITE
        sta C1,y
        iny
        iny
        bne :-
:       lda #C_ICRN             ; 2450
        sta S1+<(25*16+13)
        lda #YELLOW
        sta C1+<(25*16+13)
        jsr status
        lda #<(rooms - ROOMREC) ; 2460: the room's record
        sta rptr
        lda #>(rooms - ROOMREC)
        sta rptr+1
        ldx vP
:       lda rptr
        clc
        adc #ROOMREC
        sta rptr
        bcc :+
        inc rptr+1
:       dex
        bne :--
        ldy #0
        lda (rptr),y
        sta rcol
        lda #$FF                ; 2600-2690: the doors, keys, boulder, crown
        sta doorblk
        sta keyblk
        ldx #4
@obj:   lda vP
        cmp door_room,x
        bne @key
        lda dclosed,x
        bne :+
        cpx #4                  ; the last door stays shut until all 16 crowns are found
        bne @key
        lda vH
        cmp #16
        bcs @key
:       lda door_blk,x
        sta doorblk
        lda keycols,x
        sta doorcol
@key:   lda vP
        cmp key_room,x
        bne @next
        lda kgot,x
        bne @next
        lda key_blk,x
        sta keyblk
        stx keyl
@next:  dex
        bpl @obj
        ldy #7
        lda (rptr),y
        sta holeblk
        ldx vP
        lda #$FF
        sta fallblk
        lda rfall-1,x
        sta fallen
        beq :+
        lda holeblk
        clc
        adc #8
        sta fallblk
:       lda ctaken-1,x
        beq :+
        lda #$FF
        bne :++
:       iny
        lda (rptr),y
:       sta crownblk
        lda #95                 ; 2480-2530 the bricks, 2560-2590 the ladders, then the objects
        sta bblk
:       jsr draw_bblk
        dec bblk
        bpl :-
        lda vP
        cmp #17
        bne :+
        rts                     ; 2550
:
        ldy #1                  ; 2710-2740: the spider
:       lda (rptr),y
        sta sx0-1,y             ; x0 y0 x1 y1
        iny
        cpy #5
        bne :-
        lda (rptr),y
        sta sdx
        iny
        lda (rptr),y
        sta sdy
        lda sx0
        sta sx
        lda sy0
        sta sy
        lda #0
        sta vE
; draw the man and the spider
ov_show:
        jsr man_show
        jmp sp_show

.segment "HIGH"
; the score, the keys found, the crowns (2430-2450)
status: ldy #<(24*16+6)
        ldx #0
:       lda vS,x
        lsr
        lsr
        lsr
        lsr
        jsr digit
        lda vS,x
        and #15
        jsr digit
        inx
        cpx #3
        bne :-
        ldy #<(25*16+6)
        ldx #0
:       lda kgot,x
        beq :+
        lda #C_IKEY
        sta S1,y
        lda keycols,x
        sta C1,y
        iny
:       inx
        cpx #5
        bne :--
        ldy #<(25*16+14)
        lda vH
        ldx #0
:       cmp #10
        bcc :+
        sbc #10
        inx
        bne :-
:       pha
        txa
        jsr digit
        pla
digit:  ora #$B0                ; ROM '0'
        sta S1,y
        lda #WHITE
        sta C1,y
        iny
        rts
.code

; PROCscore: add A (high) X (low) BCD hundreds/units... adds $00AAXX
score:  sta bcd+1
        stx bcd+2
        lda #0
        sta bcd
add_bcd:
        sed
        clc
        ldx #2
:       lda vS,x
        adc bcd,x
        sta vS,x
        dex
        bpl :-
        cld
        jmp status

; text: string X (offset in strs) at S1 + Y, white
print:  lda strs,x
        beq @out
        and #63
        ora #$80
        sta S1,y
        lda #WHITE
        sta C1,y
        inx
        iny
        bne print
@out:   rts

; big letters, twice the height: line Y of the bigs table (string, screen address, colour)
big:    lda bigs,y
        sta sp
        lda bigs+1,y
        sta sp+1
        lda bigs+2,y
        sta p0
        sta p1
        lda bigs+3,y
        sta p0+1
        clc
        adc #>(COLRAM - SCREEN)
        sta p1+1
        lda bigs+4,y
        sta ccol
        ldx #0
@ch:    stx t4
        txa
        tay
        lda (sp),y
        beq @out
        cmp #' '
        beq @sp
        and #63
        tax
        lda bigmap,x
        bne @have
        lda #0                  ; make it: the ROM's rows 0-3 doubled, then 4-7
        sta p2+1
        txa
        asl
        asl
        asl
        rol p2+1
        sta p2
        lda p2+1
        adc #>ROMCH
        sta p2+1
        lda tptr
        sta bigmap,x
        jsr chaddr
        ldy #15
:       tya
        lsr
        sty t5
        tay
        lda (p2),y
        ldy t5
        sta (p3),y
        dey
        bpl :-
        lda tptr
        inc tptr
        inc tptr
@have:  ldy #0
        sta (p0),y
        clc
        adc #1
        ldy #16
        sta (p0),y
        lda ccol
        sta (p1),y
        ldy #0
        sta (p1),y
        beq @next
@sp:    lda #0
        ldy #0
        sta (p0),y
        ldy #16
        sta (p0),y
@next:  inc p0
        inc p1
        ldx t4
        inx
        bne @ch
@out:   rts

; p3 = the data of character A (0-63)
chaddr: ldx #0
        stx p3+1
        asl
        asl
        rol p3+1
        asl
        rol p3+1
        sta p3
        lda p3+1
        adc #>CHARS
        sta p3+1
        rts

; the screen address (rows 0-23) of block A's top left cell: p0 = SCREEN + it, p1 = COLRAM + it; t2 column, t3 row
blkoff: pha
        and #7
        sta t2
        asl
        sta t0
        pla
        lsr
        lsr
        lsr
        sta t3
        asl                     ; row * 32 = (row >> 3) * 256 + (row & 7) * 32
        asl
        asl
        asl
        asl
        ora t0
        sta p0
        sta p1
        lda t3
        lsr
        lsr
        lsr
        tax
        clc
        adc #>SCREEN
        sta p0+1
        txa
        clc
        adc #>COLRAM
        sta p1+1
        rts

; block A: bricks, a ladder or nothing
tile_block:
        jsr blkoff
        jsr brick
        beq @lad
        ldx #0                  ; bricks
        lda rcol
        bne @put
@lad:   jsr ladder
        bcc @none
        ldx #4
        lda #BLUE
        bne @put
@none:  ldx #8
        lda #BLACK
@put:   sta t5
        ldy #0
        jsr @two
        ldy #16
@two:   jsr @one
        iny
@one:   lda tiles,x
        sta (p0),y
        lda t5
        sta (p1),y
        inx
        rts
tiles:  .byte C_BTOP, C_BTOP, C_BBL, C_BBR, C_LADL, C_LADR, C_LADL, C_LADR, 0, 0, 0, 0

; block A ($FF: none) drawn again, with whatever stands in it
draw_block:
        cmp #$FF
        bne :+
        rts
:       sta bblk
draw_bblk:
        lda bblk
        jsr tile_block
        ldx #4
@k:     lda bblk
        cmp holeblk,x
        bne @n
        stx okind
        lda oshl,x
        sta cshape
        lda oshh,x
        sta cshape+1
        lda ohg,x
        sta oh
        lda osl,x
        sta os
        lda ocl,x
        cpx #2
        bne :+
        lda doorcol
:       cpx #3
        bne :+
        ldy keyl
        lda keycols,y
:       sta oc
        txa
        bne @pos
        dec omode               ; the hole: the boulder, or nothing once it has fallen
        lda fallen
        beq @pos
        lda #<(scratch + 48)    ; zero while the shape is shifted
        sta cshape
        lda #>(scratch + 48)
        sta cshape+1
        lda rcol
        sta oc
@pos:   lda #1
        sta ow
        lda bblk                ; across: the block's middle 8 pixels
        and #7
        asl
        asl
        asl
        asl
        ora #4
        sta ox
        lda bblk
        and #$F8
        asl
        sta oy
        lda #2
        sta ovw
        jsr ov_core
        lda #0
        sta omode
        ldx okind
@n:     dex
        bpl @k
        rts

; hole, fallen boulder, door, key, crown
oshl:   .byte <boulder_shape, <boulder_shape, <door_shape, <key_shape, <crown_shape
oshh:   .byte >boulder_shape, >boulder_shape, >door_shape, >key_shape, >crown_shape
ohg:    .byte 16, 16, 16, 8, 8
osl:    .byte S_HOLE, S_FALL, S_DOOR, S_KEY, S_CROWN
ocl:    .byte RED, RED, 0, 0, YELLOW
keycols: .byte RED, GREEN, YELLOW, BLUE, PURPLE
keepm:  .byte $F0, $0F          ; the hole: what stays of the left and right cells

; ---------------------------------------------------------------------------------------------------------------------------
; the man and the spider, drawn into characters of their own over the cells under them
man_show:
        lda vV
        ldy #0
        jsr @half
        lda vW
@half:  sec
        sbc #232
        asl
        asl
        asl
        tax
:       lda man_shapes,x
        sta mshape,y
        inx
        iny
        tya
        and #7
        bne :-
        cpy #8
        beq @ret
        lda m
        sta ox
        lda my
        sta oy
        lda #<mshape
        ldx #>mshape
        ldy #0
        jmp ov_draw
@ret:   rts

sp_show:
        lda vP
        cmp #17
        beq @out
        lda sx
        sta ox
        lda sy
        sta oy
        lda #<spider_shape
        ldx #>spider_shape
        ldy #1
        jmp ov_draw
@out:   rts

ov_hide:
        jsr sp_hide
man_hide:
        ldx #0
        beq ov_undo
sp_hide:
        ldx #1
; put back the cells under overlay X, the last drawn first
ov_undo:
        lda ovn,x
        beq @out
        sta t3
        lda #0
        sta ovn,x
        lda obase,x
        clc
        adc t3
        tax
@cell:  dex
        lda ov_lo,x
        sta p0
        sta p1
        lda ov_hi,x
        sta p0+1
        clc
        adc #>(COLRAM - SCREEN)
        sta p1+1
        ldy #0
        lda ov_ch,x
        sta (p0),y
        lda ov_co,x
        sta (p1),y
        dec t3
        bne @cell
@out:   rts

; overlay Y (0 the man, 1 the spider): shape A (low) X (high) at pixel ox (signed), oy
obase:  .byte 0, 4, 10
owid:   .byte 1, 2
ohgt:   .byte 16, 8
ocol:   .byte WHITE, GREEN
oslot:  .byte S_MAN, S_SPI
ov_draw:
        sta cshape
        stx cshape+1
        sty ovw
        lda owid,y
        sta ow
        lda ohgt,y
        sta oh
        lda ocol,y
        sta oc
        lda oslot,y
        sta os
ov_core:                        ; the objects come in here with ow oh oc os set
        ldx #71
        lda #0
:       sta scratch,x
        dex
        bpl :-
        lda oy
        and #7
        sta t3                  ; the first row in the scratch
        ldy #0
@row:   sty t4
        lda (cshape),y
        sta t0
        lda #0
        sta t1
        sta t5
        lda ow
        lsr
        bcs :+
        tya
        ora #8
        tay
        lda (cshape),y
        sta t1
:       lda ox
        and #7
        tax
        beq @st
:       lsr t0
        ror t1
        ror t5
        dex
        bne :-
@st:    ldx t3
        lda t0
        sta scratch,x
        lda t1
        sta scratch+24,x
        lda t5
        sta scratch+48,x
        inc t3
        ldy t4
        iny
        cpy oh
        bne @row
        lda t3                  ; rows of cells: ((oy & 7) + oh + 7) / 8
        clc
        adc #7
        lsr
        lsr
        lsr
        sta orows
        lda ox                  ; columns: ow, + 1 if it is not on a cell's edge
        and #7
        cmp #1
        lda ow
        adc #0
        sta ocols
        lda ox
        cmp #$80
        ror
        cmp #$80
        ror
        cmp #$80
        ror
        sta t4                  ; the first column (signed)
        lda oy
        lsr
        lsr
        lsr
        sta t5                  ; the first row
        ldx ovw
        lda obase,x
        sta okeep
        lda #0
        sta t3                  ; the cell row
@crow:  lda #0
        sta t2                  ; the cell column
@ccol:  lda t4
        clc
        adc t2
        cmp #16
        bcc :+
        jmp @skip               ; off the screen (left: negative; right: 16)
:
        sta t0
        lda t5
        clc
        adc t3
        asl
        asl
        asl
        asl                     ; row * 16 (16-23 carry)
        ora t0
        sta p0
        sta p1
        lda #>SCREEN
        adc #0
        sta p0+1
        adc #>(COLRAM - SCREEN)
        sta p1+1
        ldx okeep
        lda p0
        sta ov_lo,x
        lda p0+1
        sta ov_hi,x
        ldy #0
        lda (p1),y
        sta ov_co,x
        lda (p0),y
        sta ov_ch,x
        jsr chaddr
        lda p3
        sta p2
        lda p3+1
        sta p2+1
        ldx ovw
        lda okeep
        sec
        sbc obase,x
        clc
        adc os                  ; os + the cells drawn so far
        ldy #0
        sta (p0),y
        pha
        lda oc
        sta (p1),y
        pla
        jsr chaddr
        lda t2                  ; the scratch: column * 24 + cell row * 8
        asl
        asl
        asl
        sta t1
        asl
        adc t1
        sta t1
        lda t3
        asl
        asl
        asl
        adc t1
        tax
        lda #$FF
        bit omode
        bpl :+
        ldy t2
        lda keepm,y
:       sta cm
        ldy #0
:       lda (p2),y
        and cm
        ora scratch,x
        sta (p3),y
        inx
        iny
        cpy #8
        bne :-
        inc okeep
@skip:  inc t2
        lda t2
        cmp ocols
        beq :+
        jmp @ccol
:       inc t3
        lda t3
        cmp orows
        beq :+
        jmp @crow
:
        ldx ovw                 ; cells drawn
        lda okeep
        sec
        sbc obase,x
        sta ovn,x
        rts

; ---------------------------------------------------------------------------------------------------------------------------
.segment "LOWB"
; sound: the VIC's noise, alto and soprano voices for the original's channels 0, 1, 2
; Y: an entry of sounds (voice, pitch or noise value, length in ticks, amplitude, envelope)
play:   ldx sounds,y
        sei
        lda sounds+1,y
        sta v_val,x
        lda sounds+2,y
        sta v_dur,x
        lda sounds+3,y
        sta v_amp,x
        lda sounds+4,y
        sta v_env,x
        lda #3
        sta v_tmr,x
        sta v_on,x
        cli
        rts
sounds: .byte 2, 0, 3, 80, 0                    ; SOUND 2,-10,50,1 (the step)
        .byte 2, 1, 3, 80, 0                    ; SOUND 2,-10,75,1 (a rung)
        .byte 1, 75 + 48 - SOP0, 15, 126, 2     ; SOUND 1,2,75,6 (a key)
        .byte 1, 100 + 48 - SOP0, 8, 126, 2     ; SOUND 1,2,100,3 (a crown)
        .byte 0, 87, 3, 97, 1                   ; SOUND 0,1,6,1 (the boulder)
        .byte 0, 122, 5, 97, 1                  ; SOUND 0,1,4,2 (the spider)
        .byte 1, 0, 255, 80, 0                  ; the closing tune: its pitches are put in
        .byte 2, 0, 255, 80, 0
voff:   .byte 2, 0, 1                           ; $900B + : noise $900D, alto $900B, soprano $900C
hold:   .byte 0, 4, 0                           ; envelope: the fall a tick while the note lasts, and after it
rel:    .byte 255, 6, 20

; a 50 Hz tick
snd_tick:
        lda #0
        sta st
        ldx #2
@ch:    ldy voff,x
        lda v_on,x
        beq @off
        lda v_val,x
        cpx #0
        beq :+
        tay
        lda sop,y
        ldy voff,x
:       ora #$80
        sta $900B,y
        lda v_env,x             ; envelope 2: the pitch climbs 8 every 5 centiseconds
        cmp #2
        bne @amp
        dec v_tmr,x
        bne @amp
        lda #3
        sta v_tmr,x
        lda v_val,x
        cmp #(SOPN - 9)
        bcs @amp
        adc #8
        sta v_val,x
@amp:   ldy v_env,x
        lda v_dur,x
        beq @rel
        dec v_dur,x
        lda hold,y
        jmp @sub
@rel:   lda rel,y
@sub:   sta st2
        lda v_amp,x
        sec
        sbc st2
        bcc @stop
        beq @stop
        sta v_amp,x
        cmp st
        bcc @next
        sta st
        bcs @next
@stop:  lda #0
        sta v_on,x
        ldy voff,x
@off:   lda #0
        sta $900B,y
@next:  dex
        bpl @ch
        lda st
        ldx mute
        beq :+
        lda #0
:       lsr
        lsr
        lsr
        sta $900E
        rts
.code

; ---------------------------------------------------------------------------------------------------------------------------
.segment "TITLE"
; PROCtitle (3340)
title:  jsr cls
        ldy #0
        jsr big
        ldy #5
        jsr big
        ldy #10
        jsr big
        ldy #15
        jsr big
        jmp wait_space
s_t1:   .byte "THE TOMBS OF", 0
s_t2:   .byte "TUTANKHAMEN", 0
s_t3:   .byte "AWAIT YOU", 0
.code

; GAME OVER (280-300)
gameover:
        ldx #7                  ; the middle of the room cleared: columns 2-13, rows 8-15
@row:   lda gorow,x
        sta p0
        sta p1
        lda #>SCREEN
        sta p0+1
        lda #>COLRAM
        sta p1+1
        ldy #11
        lda #0
:       sta (p0),y
        sta (p1),y
        dey
        bpl :-
        dex
        bpl @row
        lda #T_GAME
        jsr clrmap
        ldy #35
        jsr big
        ldy #40
        jsr big
        jmp wait_space
gorow:  .repeat 8, i
        .byte <((8 + i) * 16 + 2)
        .endrepeat

; PROCcongrats (3180)
congrats:
        jsr screen              ; room 17: the bricks only
        lda vZ                  ; PROCscore(Z%*8000)
        sta t3
:       dec t3
        bmi @time
        lda #$80
        ldx #$00
        jsr score
        jmp :-
@time:  sei                     ; IF TIME<60000 PROCscore((60000-TIME)*3)
        lda time
        sta t0
        lda time+1
        sta t1
        lda time+2
        cli
        bne @msg
        sed                     ; count up to 60000 in hundredths, 3 points each (a second or two)
@bonus: lda t1
        cmp #>60000
        bcc :+
        bne @done
        lda t0
        cmp #<60000
        bcs @done
:       lda vS+2                ; carry clear
        adc #3
        sta vS+2
        lda vS+1
        adc #0
        sta vS+1
        lda vS
        adc #0
        sta vS
        inc t0
        bne @bonus
        inc t1
        bne @bonus
@done:  cld
        jsr status
@msg:   lda #T_FREE
        jsr clrmap
        ldy #20
        jsr big
        ldy #25
        jsr big
        ldy #30
        jsr big
        lda #81                 ; 3240-3270: the tune, both voices an octave apart
        sta t2
        ldx #0
@note:  stx t3
        lda t2
        clc
        adc tune_step,x
        sta t2
        clc
        adc #<(48 - SOP0)
        sta sounds+31
        sta sounds+36
        ldy #30
        jsr play
        ldy #35
        jsr play
        ldx t3
        lda tune_len,x          ; 5 centiseconds each
        asl
        asl
        adc tune_len,x
        jsr delay
        ldx t3
        inx
        cpx #10
        bne @note
        lda #0
        sta v_on+1
        sta v_on+2
        lda #255                ; FOR I=1 TO 10000:NEXT
        jsr delay
        lda #255
        jsr delay
        lda #9
        jmp delay

; ---------------------------------------------------------------------------------------------------------------------------
; big lines: string, screen address, colour
bigs:   .word s_t1, SCREEN + 5 * 16 + 2
        .byte YELLOW
        .word s_t2, SCREEN + 8 * 16 + 3
        .byte CYAN
        .word s_t3, SCREEN + 11 * 16 + 4
        .byte YELLOW
        .word s_space, SCREEN + 20 * 16 + 5
        .byte PURPLE
        .word s_cong, SCREEN + 3 * 16       ; 20
        .byte YELLOW
        .word s_esc, SCREEN + 9 * 16
        .byte CYAN
        .word s_pyr, SCREEN + 12 * 16
        .byte CYAN
        .word s_over, SCREEN + 9 * 16 + 3   ; 35
        .byte YELLOW
        .word s_space, SCREEN + 13 * 16 + 4
        .byte CYAN

strs:
s_score: .byte "SCORE:", 0
s_keys: .byte "KEYS :", 0
s_space: .byte "<SPACE>", 0
s_over: .byte "GAME OVER", 0
s_cong: .byte "CONGRATULATIONS!", 0
s_esc:  .byte "YOU HAVE ESCAPED", 0
s_pyr:  .byte "FROM THE PYRAMID", 0

        .include "vdata.inc"
