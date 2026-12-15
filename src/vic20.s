; vic20.s - the VIC-20 side of the port: start-up, the interrupt, keyboard and joystick, the man and spider as overlays on the scene.
;
; Video: see vic20.inc.  The man and spider are not sprites here: render_vic.s draws them into the characters they cover (objL / objR, a row
; of 16 pixels each), and moving one redraws the characters under where it was and where it is.
; Timing: VIA 2 timer 1 interrupts at 50 Hz (its latch set for the PAL or NTSC clock), through the KERNAL's IRQ entry and $0314.

.segment "BSS"
vic_ntsc:   .res 1              ; $FF on an NTSC VIC-20
spi_px:     .res 1              ; the spider as drawn
spi_row:    .res 1
objL:       .res 24             ; overlay rows, left and right 8 pixels: the man (16 rows), then the spider (8)
objR:       .res 24

is_ntsc = vic_ntsc

.segment "CODE"

plat_init:
        lda #0
        sta vic_ntsc
        lda $EDE4               ; the KERNAL's VIC set-up: horizontal origin 12 on a PAL machine, 5 on NTSC
        cmp #12
        beq :+
        dec vic_ntsc
:       lda #$7F                ; no VIA interrupts (RESTORE included) until the timer is set
        sta $911E
        sta $912E
        lda #<nmi
        sta $0318
        lda #>nmi
        sta $0319
        lda #<irq
        sta $0314
        lda #>irq
        sta $0315
        lda #$FF                ; keyboard: columns out on VIA 2 port B, rows in on port A
        sta $9122
        lda #0
        sta $9123
        ; video: 16 x 13 double-height characters, characters at $1000, screen RAM at $1E00 (colour RAM $9600)
        ldx #18                 ; the KERNAL's origins moved for 6 fewer columns and 3 more rows of 8 pixels
        ldy #32
        bit vic_ntsc
        bpl :+
        ldx #11
        ldy #19
:       stx $9000
        sty $9001
        lda #$80 | 16
        sta $9002
        lda #(13 << 1) | 1
        sta $9003
        lda #$FC
        sta $9005
        lda #$08                ; background and border black
        sta $900F
        lda #0
        sta $900E
        ldx #0
:       txa
        sta VSCREEN,x
        lda #0
        sta COLRAM,x
        inx
        cpx #208
        bne :-
        lda #0
        sta gdefer
        sta pace
        sta spi_px
        sta spi_row
        jsr spider_shape
        jsr cls
        jsr render_all
        jsr snd_init
        ; VIA 2 timer 1: free-running, 50 Hz
        lda $912B
        and #$7F
        ora #$40
        sta $912B
        ldx #<(1108405 / 50)
        ldy #>(1108405 / 50)
        bit vic_ntsc
        bpl :+
        ldx #<(1022727 / 50)
        ldy #>(1022727 / 50)
:       stx $9126
        sty $9127
        stx $9124
        sty $9125
        lda #$C0
        sta $912E
        cli
        rts

nmi:    rti

; the KERNAL's IRQ entry has pushed A, X, Y
irq:    lda $9124               ; acknowledge timer 1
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
        pla
        tay
        pla
        tax
        pla
        rti


; ---- keyboard and joystick -----------------------------------------------------------------
; key: X = keyboard column (VIA 2 port B, one bit low), A = row bit -> A nonzero if held
key:    stx $9120
        sta lt
        lda $9121
        eor #$FF
        and lt
        rts
joy:    lda #$7F                ; A = joystick bits, 1 = pressed (0 up, 1 down, 2 left, 3 right, 4 fire), as the C64's
        sta $9122               ; right is VIA 2 port B bit 7, an input for this read
        lda $9120
        ldx #$FF
        stx $9122
        eor #$FF
        and #$80
        lsr a
        lsr a
        lsr a
        lsr a
        sta lt
        lda $9111               ; up, down, left, fire: VIA 1 port A bits 2-5
        eor #$FF
        lsr a
        lsr a
        tax
        and #7
        ora lt
        sta lt
        txa
        and #8
        asl a
        ora lt
        rts
k_left: ldx #$EF                ; Z (INKEY-98), joystick left
        lda #$02
        jsr key
        bne :+
        jsr joy
        and #4
:       rts
k_right: ldx #$F7               ; X (INKEY-67)
        lda #$04
        jsr key
        bne :+
        jsr joy
        and #8
:       rts
k_up:   ldx #$FD                ; * (INKEY-73)
        lda #$40
        jsr key
        bne :+
        jsr joy
        and #1
:       rts
k_down: ldx #$F7                ; / , the BBC's ? key (INKEY-105)
        lda #$40
        jsr key
        bne :+
        jsr joy
        and #2
:       rts
k_space: ldx #$EF
        lda #$01
        jsr key
        bne :+
        jsr joy
        and #$10
:       rts
k_p:    ldx #$FD
        lda #$20
        jmp key


; ---- the man and spider (overlays) ----------------------------------------------------------
; man_show: the man drawn at (mpx, mrow) with shapes V%, W%  (GCOL3,7:MOVE X%,Y%:VDU V%,10,8,W%)
man_show:
        jsr old_man_box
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
        ldy #0
        jsr @rows
        lda vW
        ldy #8
        jsr @rows
        lda man_px
        ldx man_row
        ldy #16
        jmp show_box
@rows:  sec                     ; objL[Y..Y+7] := shape A
        sbc #224
        asl a
        asl a
        asl a
        tax
:       lda shapes,x
        sta objL,y
        lda #0
        sta objR,y
        inx
        iny
        tya
        and #7
        bne :-
        rts
old_man_box:                    ; rx0..ry1 := where the man was (or an empty box)
        lda #$FF
        sta rx0
        lda #0
        sta rx1
        lda #$FF
        sta ry0
        lda #0
        sta ry1
        lda man_on
        beq :+
        lda man_px
        ldx man_row
        ldy #16
        jmp box_add
:       rts

; spider_show: the spider at (spx, srow)
spider_show:
        jsr old_spider_box
        lda #1
        sta spi_on
        lda spx
        sta spi_px
        lda srow
        sta spi_row
        lda spi_px
        ldx spi_row
        ldy #8
        jmp show_box16
old_spider_box:
        lda #$FF
        sta rx0
        lda #0
        sta rx1
        lda #$FF
        sta ry0
        lda #0
        sta ry1
        lda spi_on
        beq :+
        lda spi_px
        ldx spi_row
        ldy #8
        jmp box_add16
:       rts

; the box at pixel A, row X, 8 (or 16) pixels wide, Y rows high, added to rx0..ry1; then those characters redrawn
show_box:
        jsr box_add
        jmp render_px_box
show_box16:
        jsr box_add16
        jmp render_px_box
box_add16:
        sta lt
        clc
        adc #15
        bcc box_more
        lda #$FF
        bne box_more
box_add:
        sta lt
        clc
        adc #7
box_more:
        cmp rx1
        bcc :+
        sta rx1
:       lda lt
        cmp rx0
        bcs :+
        sta rx0
:       txa
        cmp ry0
        bcs :+
        sta ry0
:       sty lt
        clc
        adc lt
        bcc :+
        lda #0
:       sec
        sbc #1
        cmp ry1
        bcc :+
        sta ry1
:       rts

; spider_shape: the spider's rows, shapes 245 and 246 side by side
spider_shape:
        ldx #7
:       lda shapes+(245-224)*8,x
        sta objL+16,x
        lda shapes+(246-224)*8,x
        sta objR+16,x
        dex
        bpl :-
        rts


; the window clear wipes the man and spider where they overlap it: here one goes if it overlaps at all
window_sprites:
        lda mpx
        ldx mrow
        ldy #16
        jsr in_window
        bcc :+
        jsr old_man_box
        lda #0
        sta man_on
        jsr render_px_box
:       lda spx
        ldx srow
        ldy #8
        jsr in_window
        bcc :+
        jsr old_spider_box
        lda #0
        sta spi_on
        jsr render_px_box
:       rts

.segment "RODATA"
; the status line (text row 25, 20 columns) in the 16 shown: score 0-4 -> 2-6, lives 7 and 9 -> 8 and 9, keys 11-15 -> 10-14, crown 17 -> 15,
; crowns 18-19 -> 16-17 (a score of six digits: 0-5 -> 2-7, main.s leaves out the five zeros the BBC puts in front)
status_col: .byte 2, 3, 4, 5, 6, 7, 7, 8, 8, 9, 9, 10, 11, 12, 13, 14, 15, 15, 16, 17
