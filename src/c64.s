; c64.s - the C64 side of the port: start-up, the interrupt, keyboard and joystick, the man and spider as sprites.

.import c64_detect_ntsc, c64_frame_counts, c64_timing_reset, c64_ntsc
is_ntsc = c64_ntsc

plat_init:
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
        rts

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
        ldx #$BF                ; ; and 7 as well, for ': VICE's positional keymap sends ;, its symbolic keymap SHIFT and 7
        lda #$04
        jsr key
        bne :+
        ldx #$F7
        lda #$01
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

bitmask_r: .byte 1, 2
bitmask_n: .byte $FE, $FD
