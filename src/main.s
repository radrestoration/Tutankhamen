; The Tombs of Tutankhamen (Jonathan Temple, Beebug vol. 5 no. 5, October 1986) - C64 port of the BBC BASIC type-in.
;
; The game logic follows the listing (bbc/TUTAN.bas) procedure by procedure; the line numbers in the comments are the original's.  Positions are kept
; in MODE 2 pixels (px 0-159, BBC pixel row 0-255 from the top) rather than BBC graphics units: X% = 8 * px, Y% = 1020 - 4 * row for every position
; the game uses, so each test and step converts exactly (X%+32 is px+4, Y%+32 is row-8, X% MOD 64 = 32 is px MOD 8 = 4, and so on).
; POINT is `probe`: the scene (gfx.s) with the man and spider added in as they were last drawn (EOR 7, EOR 2).
;
; Memory: code $0801-$57FF, sprites $5800, screen RAM $5C00, bitmap $6000 (VIC bank 1), scene $8000-$BE7F, font $C000.  RAM everywhere but I/O ($01 = $35).

.import c64_detect_ntsc, c64_frame_counts, c64_timing_reset, c64_ntsc

.segment "LOADADDR"
    .word $0801
.segment "BASIC"
    .word basic_end
    .word 10
    .byte $9E, "2061", 0         ; 10 SYS2061
basic_end:
    .word 0
.segment "CODE"
        jmp start               ; SYS 2061 lands here
; tests only (tests/vice): a room and a place to start every life in, poked while the title waits; 0 = the game's own start
test_at: .byte 0, 0, 0          ; P%, then the man's pixel column and row

.include "gfx.s"
.include "snd.s"

; ---- macros --------------------------------------------------------------------------------
.macro SOUND ch, amp, pitch, dur
        lda #ch
        sta snd_ch
        lda #<(amp)
        sta snd_amp
        lda #pitch
        sta snd_pitch
        lda #dur
        sta snd_dur
        jsr snd_sound
.endmacro

.macro PROBE dx, dy               ; A = POINT at (mpx + dx, mrow + dy) in pixels
        lda mpx
        clc
        adc #<(dx)
        sta gx
        lda mrow
        clc
        adc #<(dy)
        sta gy
        jsr probe
.endmacro

.macro PRINTBIG str, px, row, ca, cb
        lda #<str
        sta pb_str
        lda #>str
        sta pb_str+1
        lda #px
        sta pb_x
        lda #row
        sta pb_y
        lda #ca
        sta pb_a
        lda #cb
        sta pb_b
        jsr print_big
.endmacro

; ---- variables ------------------------------------------------------------------------------
.segment "ZEROPAGE"
mpx:    .res 1                  ; the man: X% = 8*mpx, Y% = 1020 - 4*mrow
mrow:   .res 1
vV:     .res 1                  ; V%, W%: the man's top and bottom shapes
vW:     .res 1
oA:     .res 1                  ; A%, B%, C%, D%: where and how he was last drawn
oB:     .res 1
oC:     .res 1
oD:     .res 1
vF:     .res 1                  ; F%: standing under the boulder
vE:     .res 1                  ; E%: 1 killed, 2 escaped
vP:     .res 1                  ; P%: room 1-17
vG:     .res 1                  ; G%: pyramid level
vZ:     .res 1                  ; Z%: lives
vS:     .res 3                  ; S%: score
vH:     .res 1                  ; H%: crowns
spx:    .res 1                  ; the spider: Q% = 8*spx, R% = 1020 - 4*srow
srow:   .res 1
ssx:    .res 1                  ; SX%/8, -SY%/4
ssy:    .res 1
sb1:    .res 1                  ; S1%..S4% as pixels / rows
sb2:    .res 1
sb3:    .res 1
sb4:    .res 1
rcol:   .res 1                  ; C%: the room's brick colour
ri:     .res 1                  ; P% - 1
lp:     .res 1                  ; loop counters
lq:     .res 1
lt:     .res 1
pv:     .res 1
pb_str: .res 2
pb_x:   .res 1
pb_y:   .res 1
pb_a:   .res 1
pb_b:   .res 1
pb_n:   .res 1
time:   .res 3                  ; TIME, centiseconds (the interrupt adds 2 per 50 Hz tick)
clock:  .res 2                  ; free-running centiseconds, for delays
pace:   .res 1                  ; milliseconds banked towards the next pass of the main loop
dig:    .res 7
man_on: .res 1                  ; the man and spider as drawn (for probe)
man_px: .res 1
man_row: .res 1
man_top: .res 1
man_bot: .res 1
spi_on: .res 1
num:    .res 3
thb:    .res 1
lr:     .res 1
rp:     .res 2
ptime:  .res 3

.import __BSS_RUN__, __BSS_SIZE__
.segment "BSS"
kgot:   .res 5                  ; K%(L,3)
dshut:  .res 5                  ; D%(L,3)
rfall:  .res 16                 ; R%(P,2)
cgot:   .res 16                 ; C%(P,2)
dbl:    .res 16                 ; PROCprint's double-height character

LOOP_MS = 68                    ; one pass of the original's main loop (REPEAT PROCman:PROCspider): 63-70 ms measured in beebjit

.segment "CODE"
start:
        sei
        lda #$35
        sta $01
        ldx #$FF
        txs
        cld
        ; BSS is not in the file: zero it (render_cell's marks start clear; a test run must not depend on what LOAD left there)
        lda #<__BSS_RUN__
        sta rp
        lda #>__BSS_RUN__
        sta rp+1
        ldx #>(__BSS_SIZE__ + 255)
        lda #0
        tay
:       sta (rp),y
        iny
        bne :-
        inc rp+1
        dex
        bne :-
        jsr c64_timing_reset
        jsr c64_detect_ntsc
        ; the upper/lower case character set, from the character ROM
        lda #$33
        sta $01
        ldx #0
:       .repeat 4, i
        lda $D800 + i*256,x
        sta FONT + i*256,x
        .endrepeat
        inx
        bne :-
        lda #$35
        sta $01
        ; video: VIC bank 1, multicolour bitmap at $6000, screen RAM $5C00
        lda $DD02
        ora #3
        sta $DD02
        lda $DD00
        and #$FC
        ora #2
        sta $DD00
        lda #$78
        sta $D018
        lda #$18
        sta $D016
        lda #0
        sta $D020
        sta $D021
        sta $D015
        sta $D01C
        sta $D017
        sta $D01B
        lda #3
        sta $D01D               ; both sprites twice as wide: one MODE 2 pixel each bit
        lda #$60
        sta SCREEN+$3F8
        lda #$61
        sta SCREEN+$3F9
        lda #1
        sta $D027
        lda #5
        sta $D028
        jsr spider_shape
        ; keyboard
        lda #$FF
        sta $DC02
        lda #0
        sta $DC03
        lda #0
        sta gdefer
        sta pace
        jsr cls
        jsr render_all
        lda #$3B
        sta $D011
        jsr snd_init
        ; interrupts
        lda #<irq
        sta $FFFE
        lda #>irq
        sta $FFFF
        lda #<nmi
        sta $FFFA
        lda #>nmi
        sta $FFFB
        lda #$7F
        sta $DC0D
        sta $DD0D
        lda $DC0D
        lda $DD0D
        lda #250
        sta $D012
        lda #1
        sta $D01A
        sta $D019
        cli
        lda #0
        sta vF
        jsr title               ; 120
game:   jsr setvars             ; 170
life:   jsr reset               ; 190
enter:  lda vP
        jsr screen              ; 200
loop:   jsr pace_wait
        jsr man                 ; 220
        jsr spider              ; 230
        lda vE
        beq loop                ; 240
        cmp #1
        bne :+
        jsr killed              ; 250
:       lda vZ
        beq @over
        lda vE
        cmp #2
        bne life                ; 260
        jsr congrats            ; 270
        jmp game
@over:  jsr gameover
        jmp game

nmi:    rti

irq:    pha
        txa
        pha
        tya
        pha
        lda #1
        sta $D019
        jsr c64_frame_counts
        bcc @out
        clc                     ; a BBC 50 Hz tick: 2 centiseconds
        lda time
        adc #2
        sta time
        bcc :+
        inc time+1
        bne :+
        inc time+2
:       clc
        lda clock
        adc #2
        sta clock
        bcc :+
        inc clock+1
:       lda pace
        clc
        adc #20
        bcc :+
        lda #$FF
:       sta pace
        jsr snd_cs
        jsr snd_cs
@out:   pla
        tay
        pla
        tax
        pla
        rti

; one pass of the main loop every LOOP_MS, as the original's BASIC took
pace_wait:
:       lda pace
        cmp #LOOP_MS
        bcc :-
        sei
        lda pace
        sec
        sbc #LOOP_MS
        cmp #LOOP_MS
        bcc :+
        lda #0                  ; fell behind (a room being drawn): no catching up
:       sta pace
        cli
        rts

; wait A centiseconds
delay:
        sta lt
        lda clock
        sta num
:       lda clock
        sec
        sbc num
        cmp lt
        bcc :-
        rts

; ---- keyboard and joystick -----------------------------------------------------------------
; key: X = keyboard column (CIA 1 port A, one bit low), A = row bit -> A nonzero if held
key:    stx $DC00
        sta lt
        lda $DC01
        eor #$FF
        and lt
        rts
joy:    lda #$FF                ; A = joystick 2 bits, 1 = pressed (0 up, 1 down, 2 left, 3 right, 4 fire)
        sta $DC00
        lda $DC00
        eor #$FF
        and #$1F
        rts
k_left: ldx #$FD                ; Z (INKEY-98), joystick left
        lda #$10
        jsr key
        bne :+
        jsr joy
        and #4
:       rts
k_right: ldx #$FB               ; X (INKEY-67)
        lda #$80
        jsr key
        bne :+
        jsr joy
        and #8
:       rts
k_up:   ldx #$BF                ; * (INKEY-73)
        lda #$02
        jsr key
        bne :+
        jsr joy
        and #1
:       rts
k_down: ldx #$BF                ; / , the BBC's ? key (INKEY-105)
        lda #$80
        jsr key
        bne :+
        jsr joy
        and #2
:       rts
k_space: ldx #$7F
        lda #$10
        jsr key
        bne :+
        jsr joy
        and #$10
:       rts
k_p:    ldx #$DF
        lda #$02
        jmp key

; GET = 32: a fresh press of SPACE (or fire)
wait_space:
:       jsr k_space
        bne :-
:       jsr k_space
        beq :-
        rts

; ---- POINT ---------------------------------------------------------------------------------
; probe: A = the colour POINT reads at pixel (gx, gy)
probe:
        jsr getpix
        sta pv
        lda man_on
        beq @spi
        lda gx
        sec
        sbc man_px
        bcc @spi
        cmp #8
        bcs @spi
        tax
        lda gy
        sec
        sbc man_row
        bcc @spi
        cmp #16
        bcs @spi
        tay
        lda man_top
        cpy #8
        bcc :+
        lda man_bot
:       jsr shape_bit
        beq @spi
        lda pv
        eor #7
        sta pv
@spi:   lda spi_on
        beq @out
        lda gx
        sec
        sbc spx
        bcc @out
        cmp #16
        bcs @out
        tax
        lda gy
        sec
        sbc srow
        bcc @out
        cmp #8
        bcs @out
        tay
        lda #245
        cpx #8
        bcc :+
        lda #246
:       jsr shape_bit
        beq @out
        lda pv
        eor #2
        sta pv
@out:   lda pv
        rts
; A = shape (224-246), X = pixel column (low 3 bits), Y = row (low 3 bits) -> A nonzero if set
shape_bit:
        sec
        sbc #224
        asl a
        asl a
        asl a
        sta lt
        tya
        and #7
        ora lt
        tay
        txa
        and #7
        tax
        lda shapes,y
        and bitmask,x
        rts

; ---- the man and spider (sprites) -------------------------------------------------------------
; man_show: the man drawn at (mpx, mrow) with shapes V%, W%  (GCOL3,7:MOVE X%,Y%:VDU V%,10,8,W%)
man_show:
        lda mpx
        sta man_px
        lda mrow
        sta man_row
        lda vV
        sta man_top
        lda vW
        sta man_bot
        lda #1
        sta man_on
        lda vV
        sec
        sbc #224
        asl a
        asl a
        asl a
        tax
        ldy #0
:       lda shapes,x
        sta SPRMAN,y
        inx
        iny
        iny
        iny
        cpy #24
        bne :-
        lda vW
        sec
        sbc #224
        asl a
        asl a
        asl a
        tax
:       lda shapes,x
        sta SPRMAN,y
        inx
        iny
        iny
        iny
        cpy #48
        bne :-
        lda mpx
        ldx mrow
        ldy #0
        jmp sprite_at
; spider_show: the spider at (spx, srow)
spider_show:
        lda #1
        sta spi_on
        lda spx
        ldx srow
        ldy #1
; sprite Y at pixel A, row X (X-expanded: 2 hires pixels a MODE 2 pixel)
sprite_at:
        sta lt
        txa
        clc
        adc #42                 ; BBC row 8 is the first raster line of the display (50)
        pha
        tya
        asl a
        tax
        pla
        sta $D001,x
        lda lt
        asl a
        php
        clc
        adc #24
        sta $D000,x
        lda #0
        rol a                   ; carry from the add
        plp
        adc #0                  ; and from the doubling
        beq @lo
        lda $D010
        ora bitmask_r,y
        bne @msb
@lo:    lda $D010
        and bitmask_n,y
@msb:   sta $D010
        lda $D015
        ora bitmask_r,y
        sta $D015
        rts
spider_shape:                   ; shapes 245, 246 side by side
        ldx #0
        ldy #0
:       lda shapes+(245-224)*8,x
        sta SPRSPI,y
        lda shapes+(246-224)*8,x
        sta SPRSPI+1,y
        lda #0
        sta SPRSPI+2,y
        iny
        iny
        iny
        inx
        cpx #8
        bne :-
        lda #0
:       sta SPRSPI,y
        iny
        cpy #63
        bne :-
        ldx #63
:       sta SPRMAN,x            ; the man: only the first byte of his 16 rows is ever set
        dex
        bpl :-
        rts

; ---- PROCman (1000) ----------------------------------------------------------------------------
man:
        lda mpx
        sta oA
        lda mrow
        sta oB
        lda vV
        sta oC
        lda vW
        sta oD
        jsr k_p                                 ; 1020
        beq :+
        jsr pause
:       lda vF                                  ; 1030
        beq @left
        PROBE 3, -2
        cmp #14
        beq @left
        lda mpx
        and #7
        cmp #4
        bne @left
        jsr fall
@left:  jsr k_left                              ; 1040
        beq @right
        PROBE -1, 9
        jsr mod15
        bne @right
        lda mrow
        and #15
        cmp #8
        bne @right
        lda mpx
        sec
        sbc #4
        sta mpx
        jsr flipW
        SOUND $12, -10, 50, 1
        lda vV
        cmp #233
        beq @right
        lda #233
        sta vV
        lda #236
        sta vW
@right: jsr k_right                             ; 1050
        beq @up
        PROBE 8, 9
        jsr mod15
        bne @up
        lda mrow
        and #15
        cmp #8
        bne @up
        lda mpx
        clc
        adc #4
        sta mpx
        jsr flipW
        SOUND $12, -10, 50, 1
        lda vV
        cmp #232
        beq @up
        lda #232
        sta vV
        lda #234
        sta vW
@up:    jsr k_up                                ; 1060
        beq @down
        PROBE 0, -2
        cmp #15
        bne @down
        lda mpx
        and #15
        cmp #4
        bne @down
        lda mrow
        sec
        sbc #8
        sta mrow
        jsr climbed
@down:  jsr k_down                              ; 1070
        beq @draw
        PROBE 0, 17
        cmp #15
        bne @draw
        lda mpx
        and #15
        cmp #4
        bne @draw
        lda mrow
        clc
        adc #8
        sta mrow
        jsr climbed
@draw:  lda oD                                  ; 1080
        cmp vW
        beq :+
        jsr man_show
:       PROBE 1, 6                              ; 1090
        beq :+
        cmp #6
        bcs :+
        jsr getkey
:       PROBE 1, 5                              ; 1100
        cmp #12
        bne :+
        lda mpx
        and #7
        cmp #4
        bne :+
        jsr crown
:       PROBE 3, -2                             ; 1110
        cmp #14
        bne :+
        lda #1
        sta vF
:       lda mpx                                 ; 1120
        cmp #16
        bcc @new
        cmp #137
        bcs @new
        lda mrow
        cmp #16
        bcc @new
        cmp #177
        bcs @new
        rts
@new:   jmp newroom

mod15:  cmp #15                 ; Z set if A MOD 15 = 0 (A is 0-15)
        beq :+
        cmp #0
:       rts
flipW:  lda vW
        eor #1
        sta vW
        rts
climbed:
        lda vV
        eor #1
        sta vV
        jsr flipW
        SOUND $12, -10, 75, 1
        lda oC
        cmp #238
        beq :+
        lda #238
        sta vV
        lda #240
        sta vW
:       rts

; PROCfall (1150)
fall:   ldx vP
        dex
        lda #1
        sta rfall,x
        SOUND 0, 1, 150, 1
        jsr boulder_xy
        jsr boulder_eor
        lda gy0
        clc
        adc #16
        sta gy0
        jsr boulder_eor
        lda #0
        sta vF
        rts
; gx0, gy0 := where room P%'s boulder sits (MOVE R%(P%-1,0)*128+32,1052-R%(P%-1,1)*64)
boulder_xy:
        ldx vP
        dex
        lda boulder_x,x
        ldy boulder_y,x
        jmp obj_xy
; A = data x, Y = data y -> gx0 = 16x + 4, gy0 = 16y - 8
obj_xy: asl a
        asl a
        asl a
        asl a
        ora #4
        sta gx0
        tya
        asl a
        asl a
        asl a
        asl a
        sec
        sbc #8
        sta gy0
        rts
; the boulder (GCOL 3,10: VDU 229,10,8,230) at gx0, gy0
boulder_eor:
        lda #1
        sta gmode
        lda #10
        sta gfg
        lda #229
        ldx #230
; shape A at (gx0, gy0) and shape X 8 rows below it (VDU A,10,8,X); gmode and gfg set.  gx0 / gy0 are kept.
two_high:
        stx thb
        jsr vdu_gfx
        lda gy0
        pha
        clc
        adc #8
        sta gy0
        lda thb
        jsr vdu_gfx
        pla
        sta gy0
        rts

; PROCnew (1230)
newroom:
        lda vF
        beq :+
        ldx vP
        dex
        lda #1
        sta rfall,x
        lda #0
        sta vF
:       lda mpx                 ; 1250
        cmp #137
        bcc :+
        inc vP
        lda #16
        sta mpx
:       lda mpx                 ; 1260
        cmp #16
        bcs :+
        dec vP
        lda #136
        sta mpx
:       lda mrow                ; 1270: P% = P% - (G%*2-2), G% = G% - 1
        cmp #16
        bcs :+
        lda vG
        asl a
        sta lt
        lda vP
        sec
        sbc lt
        clc
        adc #2
        sta vP
        dec vG
        lda #176
        sta mrow
:       lda mrow                ; 1280: P% = P% + G%*2, G% = G% + 1
        cmp #177
        bcc :+
        lda vG
        asl a
        clc
        adc vP
        sta vP
        inc vG
        lda #16
        sta mrow
:       lda vP                  ; 1290
        cmp #17
        bne :+
        lda #2
        sta vE
        rts
:       jmp screen

; PROCkey (1320)
getkey:
        ldx #0
:       lda key_room,x
        cmp vP
        beq @found
        inx
        cpx #5
        bne :-
        rts                     ; no key in this room: the original stops with "Subscript out of range" here
@found: stx lp
        SOUND $11, 2, 75, 6
        ldx lp
        lda #1
        sta kgot,x
        inx
        stx gfg
        lda #1
        sta gmode
        lda mpx
        sta gx0
        lda mrow
        sta gy0
        lda #242
        jsr vdu_gfx
        ldx lp
        lda #0
        sta dshut,x
        lda #<250
        ldx #>250
        jmp score16

; PROCcrown (1400)
crown:  ldx vP
        dex
        lda #1
        sta cgot,x
        SOUND $11, 2, 100, 3
        lda #1
        sta gmode
        lda #12
        sta gfg
        lda mpx
        sta gx0
        lda mrow
        sta gy0
        lda #231
        jsr vdu_gfx
        inc vH
        lda #100
        ldx #0
        jmp score16

; PROCspider (1460)
spider: jsr spider_hit          ; 1470
        lda spx                 ; 1480-1500
        clc
        adc ssx
        sta spx
        lda srow
        clc
        adc ssy
        sta srow
        jsr spider_show
        lda ssx                 ; 1510
        beq @y
        lda spx
        cmp sb1
        beq :+
        cmp sb3
        bne @y
:       lda #0
        sec
        sbc ssx
        sta ssx
@y:     lda ssy                 ; 1520
        beq @hit
        lda srow
        cmp sb2
        beq :+
        cmp sb4
        bne @hit
:       lda #0
        sec
        sbc ssy
        sta ssy
@hit:                           ; 1530
; IF ABS((R%+16)-Y%)<48 IF ABS((Q%+32)-X%)<96 E%=1:  |mrow - srow + 4| < 12 and |spx - mpx + 4| < 12
spider_hit:
        lda mrow
        clc
        adc #4
        sec
        sbc srow
        bcs :+
        eor #$FF
        adc #1
:       cmp #12
        bcs @no
        lda spx
        clc
        adc #4
        sec
        sbc mpx
        bcs :+
        eor #$FF
        adc #1
:       cmp #12
        bcs @no
        lda #1
        sta vE
@no:    rts

; PROCpause (1560)
pause:  sei
        lda time
        sta ptime
        lda time+1
        sta ptime+1
        lda time+2
        sta ptime+2
        cli
:       jsr k_p                 ; (GET first returns the P itself)
        bne :-
@lp:    ldx #$7F                ; Q: *FX 210,1
        lda #$40
        jsr key
        beq :+
        lda #1
        sta snd_mute
:       ldx #$FD                ; S: *FX 210,0
        lda #$20
        jsr key
        beq :+
        lda #0
        sta snd_mute
:       ldx #$FB                ; R: start the room again, a life lost
        lda #$02
        jsr key
        beq :+
        lda #1
        sta vE
        bne @out
:       ldx #$FB                ; C: carry on
        lda #$10
        jsr key
        bne @out
        jsr joy                 ; (fire carries on too)
        and #$10
        beq @lp
@out:   sei
        lda ptime
        sta time
        lda ptime+1
        sta time+1
        lda ptime+2
        sta time+2
        cli
        rts

; PROCscore (1640): S% += A/X (16 bits, score16) or num (24 bits, score); the score, crowns and keys on the status line
score16:
        sta num
        stx num+1
        lda #0
        sta num+2
score:  clc
        lda vS
        adc num
        sta vS
        sta num
        lda vS+1
        adc num+1
        sta vS+1
        sta num+1
        lda vS+2
        adc num+2
        sta vS+2
        sta num+2
        jsr todec
        lda #7
        sta gfg
        lda #0
        sta gbg
        ldx #0                  ; LEFT$("00000",5-LEN(STR$(S%)))+STR$(S%)
:       lda dig,x
        bne :+
        inx
        cpx #2
        bne :-
:       lda #0
        sta lp
        cpx #2                  ; six digits or more: 5-LEN is negative and LEFT$ gives all of "00000"
        bcs @d
        stx lq
:       lda #'0'
        ldx lp
        ldy #25
        jsr vdu_text
        inc lp
        lda lp
        cmp #5
        bne :-
        ldx lq
@d:     stx lq
        lda dig,x
        ora #'0'
        ldx lp
        ldy #25
        jsr vdu_text
        inc lp
        ldx lq
        inx
        cpx #7
        bne @d
        lda vH                  ; H% (left-aligned, as PRINT;H% does)
        cmp #10
        bcc @h1
        sbc #10
        pha
        lda #'1'
        ldx #18
        ldy #25
        jsr vdu_text
        pla
        ora #'0'
        ldx #19
        bne @h2
@h1:    ora #'0'
        ldx #18
@h2:    ldy #25
        jsr vdu_text
        lda #11                 ; the keys held, each in its colour
        sta lp
        lda #0
        sta lq
@k:     ldx lq
        lda kgot,x
        beq :+
        inx
        stx gfg
        lda #242
        ldx lp
        ldy #25
        jsr vdu_text
        inc lp
:       inc lq
        lda lq
        cmp #5
        bne @k
        rts

; num (24 bits) -> dig[0..6], decimal
todec:  ldx #0
@d:     lda #0
        sta dig,x
@s:     sec
        lda num
        sbc p10_0,x
        tay
        lda num+1
        sbc p10_1,x
        sta lt
        lda num+2
        sbc p10_2,x
        bcc @nx
        sta num+2
        lda lt
        sta num+1
        sty num
        inc dig,x
        bne @s
@nx:    inx
        cpx #7
        bne @d
        rts

; PROCkilled (1730)
killed: dec vZ
        SOUND 0, 1, 100, 2
        lda #36                 ; FOR N%=1 TO 2000:NEXT
        jmp delay

; PROCreset (1780)
reset:  lda #3
        sta vP
        lda #2
        sta vG
        jsr man_start
        lda test_at
        beq :+
        sta vP
        lda test_at+1
        sta mpx
        lda test_at+2
        sta mrow
:       ldx #15
        lda #0
:       sta rfall,x
        dex
        bpl :-
        rts
man_start:
        lda #84                 ; X% = 672
        sta mpx
        lda #152                ; Y% = 412
        sta mrow
        lda #232
        sta vV
        lda #234
        sta vW
        rts

; PROCsetvars (2070)
setvars:
        lda #3
        sta vZ
        sta vP
        lda #2
        sta vG
        lda #0
        sta vS
        sta vS+1
        sta vS+2
        sta vH
        sei
        sta time
        sta time+1
        sta time+2
        cli
        jsr man_start
        ldx #4
:       lda #0
        sta kgot,x
        lda #1
        sta dshut,x
        dex
        bpl :-
        ldx #15
        lda #0
:       sta cgot,x
        dex
        bpl :-
        rts

; PROCend (1850)
gameover:
        jsr snd_flush_all
        lda #32                 ; VDU 28,4,16,15,9 and CLS: text columns 4-15, rows 9-16
        sta rx0
        lda #127
        sta rx1
        lda #72
        sta ry0
        lda #135
        sta ry1
        lda #0
        sta gfg
        jsr fill_rect
        jsr window_sprites
        PRINTBIG s_over, 36, 80, 1, 3
        PRINTBIG s_space, 44, 112, 4, 6
        jmp wait_space
; the window clear wipes the man and spider where they overlap it: here a sprite goes if it overlaps at all
window_sprites:
        lda mpx
        ldx mrow
        ldy #16
        jsr in_window
        bcc :+
        lda #0
        sta man_on
        lda $D015
        and #$FE
        sta $D015
:       lda spx
        ldx srow
        ldy #8
        jsr in_window
        bcc :+
        lda #0
        sta spi_on
        lda $D015
        and #$FD
        sta $D015
:       rts
; carry set if the box at pixel A, row X (8-16 pixels wide, Y rows high) meets pixels 32-127, rows 72-135
in_window:
        cmp #128
        bcs @no
        cmp #32-15
        bcc @no
        stx lt
        cpx #136
        bcs @no
        tya
        clc
        adc lt
        cmp #73
        bcc @no
        sec
        rts
@no:    clc
        rts

; PROCprint (1930): double-height text in colour pb_a, its shadow in pb_b one pixel left and one row down
print_big:
        lda #1
        sta pb_n
@ch:    ldy pb_n
        dey
        lda (pb_str),y
        beq @done
        jsr glyph_ptr
        ldy #0
        ldx #0
:       lda (gptr),y
        sta dbl,x
        sta dbl+1,x
        inx
        inx
        iny
        cpy #8
        bne :-
        lda #0
        sta gmode
        sta gopq
        lda pb_n
        asl a
        asl a
        asl a
        clc
        adc pb_x
        sta gx0
        lda pb_y
        sta gy0
        lda pb_a
        sta gfg
        jsr plot_dbl
        dec gx0
        inc gy0
        lda pb_b
        sta gfg
        jsr plot_dbl
        inc pb_n
        bne @ch
@done:  rts
plot_dbl:
        lda #<dbl
        sta gptr
        lda #>dbl
        sta gptr+1
        jsr plot_glyph
        lda #<(dbl+8)
        sta gptr
        lda #>(dbl+8)
        sta gptr+1
        lda gy0
        pha
        clc
        adc #8
        sta gy0
        jsr plot_glyph
        pla
        sta gy0
        rts

; PROCscreen (2410): room A
screen: sta vP
        sec
        sbc #1
        sta ri
        lda #1
        sta gdefer
        jsr cls                 ; 2420
        lda #7                  ; 2430: the lives left
        sta gfg
        lda #0
        sta gbg
        lda #7
        sta lp
        ldx vZ
        dex
        stx lq
:       lda lq
        beq :+
        lda #232
        ldx lp
        ldy #25
        jsr vdu_text
        inc lp
        inc lp
        dec lq
        jmp :-
:       lda #0                  ; 2440
        sta num
        sta num+1
        sta num+2
        jsr score
        lda #3                  ; 2450: the crown
        sta gfg
        lda #231
        ldx #17
        ldy #25
        jsr vdu_text
        ldx ri                  ; 2460-2470
        lda room_colour,x
        sta rcol
        ; 2480-2530: the bricks
        lda #4
        sta gbg
        lda rcol
        sta gfg
        lda #0
        sta lp                  ; L%
@brow:  ldx lp
        lda room_rows_lo,x
        sta rp
        lda room_rows_hi,x
        sta rp+1
        ldy ri
        lda (rp),y
        sta lr
        lda #0
        sta lq                  ; N%
@bbit:  lsr lr
        bcc @bnext
        lda lq                  ; text column N%*2+2, row L%*2+1
        asl a
        clc
        adc #2
        sta lt
        lda lp
        asl a
        sta thb
        inc thb
        lda #224
        ldx lt
        ldy thb
        jsr vdu_text
        lda #224
        ldx lt
        inx
        ldy thb
        jsr vdu_text
        inc thb
        lda #225
        ldx lt
        ldy thb
        jsr vdu_text
        lda #226
        ldx lt
        inx
        ldy thb
        jsr vdu_text
@bnext: inc lq
        lda lq
        cmp #8
        bne @bbit
        inc lp
        lda lp
        cmp #12
        bne @brow
        lda vP                  ; 2550
        cmp #17
        bne :+
        jmp @shown
:       ; 2560-2590: ladders, in columns 1-6, where a block is empty and so is the one below or above
        lda #1
        sta lp
@lcol:  lda lp
        asl a
        asl a
        asl a
        asl a
        clc
        adc #16
        sta lq                  ; pixel column
        lda #11
        sta lr
@lrow:  lda lr
        asl a
        asl a
        asl a
        asl a
        clc
        adc #8
        sta pb_n                ; pixel row
        lda lq
        sta gx
        lda pb_n
        sta gy
        jsr getpix
        bne @lnext
        lda pb_n
        clc
        adc #17
        sta gy
        jsr getpix
        beq @ladder
        lda pb_n
        sec
        sbc #1
        sta gy
        jsr getpix
        bne @lnext
@ladder: lda #1
        sta gmode
        lda #15
        sta gfg
        lda lq
        sta gx0
        lda pb_n
        sta gy0
        lda #227
        ldx #227
        jsr two_high
        lda gx0
        clc
        adc #8
        sta gx0
        lda #228
        ldx #228
        jsr two_high
@lnext: dec lr
        bpl @lrow
        inc lp
        lda lp
        cmp #7
        bne @lcol
        ; 2600-2630: keys and doors
        lda #0
        sta lp
@key:   lda #0
        sta gmode
        ldx lp
        inx
        stx gfg
        dex
        lda key_room,x
        cmp vP
        bne @door
        lda kgot,x
        bne @door
        lda key_x,x
        ldy key_y,x
        jsr obj_xy
        lda #242
        jsr vdu_gfx
@door:  ldx lp
        lda door_room,x
        cmp vP
        bne @knext
        lda dshut,x
        bne :+
        cpx #4
        bne @knext
        lda vH
        cmp #16
        bcs @knext
:       lda door_x,x
        ldy door_y,x
        jsr obj_xy
        lda #243
        ldx #244
        jsr two_high
@knext: inc lp
        lda lp
        cmp #5
        bne @key
        ; 2640-2680: the boulder on its blue block, fallen or not
        jsr boulder_xy
        lda gx0
        sta rx0
        clc
        adc #7
        sta rx1
        lda gy0
        sta ry0
        clc
        adc #15
        sta ry1
        lda #4
        sta gfg
        jsr fill_rect
        ldx ri
        lda rfall,x
        beq :+
        lda gy0
        clc
        adc #16
        sta gy0
:       jsr boulder_eor
        ldx ri                  ; 2690: the crown
        lda cgot,x
        bne :+
        lda crown_x,x
        ldy crown_y,x
        jsr obj_xy
        lda #1
        sta gmode
        lda #12
        sta gfg
        lda #231
        jsr vdu_gfx
:       jsr render_all
        lda #0
        sta gdefer
        jsr man_show            ; 2700
        ldx ri                  ; 2710-2740: the spider
        lda room_s1,x
        jsr x16
        sta sb1
        lda room_s2,x
        jsr x16
        sta sb2
        lda room_s3,x
        jsr x16
        sta sb3
        lda room_s4,x
        jsr x16
        sta sb4
        lda room_sx,x           ; SX% / 8
        cmp #$80
        ror a
        cmp #$80
        ror a
        cmp #$80
        ror a
        sta ssx
        lda room_sy,x           ; -SY% / 4
        cmp #$80
        ror a
        cmp #$80
        ror a
        eor #$FF
        clc
        adc #1
        sta ssy
        lda #0
        sta vE
        lda sb1
        sta spx
        lda sb2
        sta srow
        jmp spider_show
@shown: jsr render_all
        lda #0
        sta gdefer
        rts
x16:    asl a
        asl a
        asl a
        asl a
        rts

; PROCcongrats (3180)
congrats:
        lda #17
        jsr screen
        lda #0                  ; PROCscore(Z%*8000)
        sta num
        sta num+1
        sta num+2
        ldx vZ
        beq @tb
:       lda num
        clc
        adc #<8000
        sta num
        lda num+1
        adc #>8000
        sta num+1
        dex
        bne :-
@tb:    jsr score
        sei                     ; IF TIME<60000 PROCscore((60000-TIME)*3)
        lda time
        sta num
        lda time+1
        sta num+1
        lda time+2
        cli
        bne @msg
        lda num
        sec
        sbc #<60000
        lda num+1
        sbc #>60000
        bcs @msg
        lda #<60000
        sec
        sbc num
        sta num
        sta lt
        lda #>60000
        sbc num+1
        sta num+1
        sta lq
        lda #0
        sta num+2
        asl num                 ; *2
        rol num+1
        rol num+2
        lda num                 ; + itself
        clc
        adc lt
        sta num
        lda num+1
        adc lq
        sta num+1
        lda num+2
        adc #0
        sta num+2
        jsr score
@msg:   PRINTBIG s_cong, 8, 31, 1, 3
        PRINTBIG s_esc, 8, 79, 4, 6
        PRINTBIG s_pyr, 8, 103, 4, 6
        jsr snd_flush_all       ; 3240-3270: the tune
        lda #81
        sta lr
        lda #0
        sta lp
@note:  ldx lp
        lda lr
        clc
        adc tune_step,x
        sta lr
        lda tune_len,x
        sta snd_dur
        lda #1
        sta snd_ch
        lda #<-10
        sta snd_amp
        lda lr
        sta snd_pitch
        jsr snd_sound
        lda #2
        sta snd_ch
        lda #<-5
        sta snd_amp
        lda lr
        clc
        adc #48
        sta snd_pitch
        jsr snd_sound
        inc lp
        lda lp
        cmp #10
        bne @note
:       lda qcount+2            ; REPEAT UNTIL ADVAL(-7)=15
        bne :-
        lda #255                ; FOR I=1 TO 10000:NEXT
        jsr delay
        lda #255
        jsr delay
        lda #9
        jmp delay

; PROCtitle (3340)
title:  PRINTBIG s_t1, 28, 47, 1, 3
        PRINTBIG s_t2, 32, 71, 4, 6
        PRINTBIG s_t3, 41, 95, 1, 3
        PRINTBIG s_space, 48, 167, 4, 5
        jsr snd_flush_all
        jmp wait_space

.segment "RODATA"
s_t1:   .byte "The Tombs of", 0
s_t2:   .byte "TUTANKHAMEN", 0
s_t3:   .byte "Await you", 0
s_space: .byte "<SPACE>", 0
s_over: .byte "GAME OVER", 0
s_cong: .byte "Congratulations!", 0
s_esc:  .byte "You have escaped", 0
s_pyr:  .byte "from the Pyramid", 0

bitmask:   .byte $80, $40, $20, $10, $08, $04, $02, $01
bitmask_r: .byte 1, 2
bitmask_n: .byte $FE, $FD
; logical colour -> C64 colour, with the game's palette (VDU 19 in 2100-2110: 8 white, 10 red, 12 yellow, 13 green, 14 red, 15 blue; 9 and 11 unused)
phys:   .byte 0, 2, 5, 7, 6, 4, 3, 1, 1, 2, 2, 7, 7, 5, 2, 6
p10_0:  .byte <1000000, <100000, <10000, <1000, <100, <10, <1
p10_1:  .byte >1000000 & 255, >100000 & 255, >10000, >1000, 0, 0, 0
p10_2:  .byte ^1000000, ^100000, 0, 0, 0, 0, 0
crow_lo: .repeat 25, i
        .byte <(SCENE + i*640)
        .endrepeat
crow_hi: .repeat 25, i
        .byte >(SCENE + i*640)
        .endrepeat
colofs_lo: .repeat 40, i
        .byte <(i*16)
        .endrepeat
colofs_hi: .repeat 40, i
        .byte >(i*16)
        .endrepeat
bmrow_lo: .repeat 25, i
        .byte <(BITMAP + i*320)
        .endrepeat
bmrow_hi: .repeat 25, i
        .byte >(BITMAP + i*320)
        .endrepeat
colx8_lo: .repeat 40, i
        .byte <(i*8)
        .endrepeat
colx8_hi: .repeat 40, i
        .byte >(i*8)
        .endrepeat
scrrow_lo: .repeat 25, i
        .byte <(SCREEN + i*40)
        .endrepeat
scrrow_hi: .repeat 25, i
        .byte >(SCREEN + i*40)
        .endrepeat
.include "data.inc"
