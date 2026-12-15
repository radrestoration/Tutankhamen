; render_vic.s - the scene shown on the VIC-20's 16 x 13 double-height characters (gfx.s has the scene itself; vic20.inc the layout)
;
; A VIC character is 8 x 16 pixels in one colour on black: the scene cells (c, r), (c+1, r), (c, r+1), (c+1, r+1) with c = 4 + 2*cx, r = 2*cy.
; Its colour: white where the man is, green where the spider is (and then every colour but black and blue is lit), otherwise the highest
; logical colour present that is not the room's bricks (C%) or blue (logical 4, behind the bricks), then the bricks, then blue; the pixels lit
; are those of that physical colour.  (Highest: PROCprint's shadow colour, drawn last, is the one the BBC's double-height titles show most.)  The 25th scene row (the status line) is VIC row 12's top half.

.segment "ZEROPAGE"
rbuf:   .res 64                 ; the four scene cells: top left, top right, bottom left, bottom right
rcx:    .res 1                  ; VIC cell column 0-15, row 0-12
rcy:    .res 1
rmlo:   .res 1                  ; logical colours present (bit c)
rmhi:   .res 1
rfg:    .res 1                  ; physical colour shown
rall:   .res 1                  ; nonzero: an overlay is here, light every colour but 0 and blue
rov:    .res 1                  ; nonzero: ov holds overlay rows
rx0c:   .res 1                  ; render_px_box in cells
rx1c:   .res 1
ry0c:   .res 1
ry1c:   .res 1
ox:     .res 1                  ; overlay: pixel column, row, rows high, first row in objL/objR
oy:     .res 1
oh:     .res 1
ob:     .res 1
os:     .res 1                  ; overlay shift
ocx:    .res 1                  ; the cell's left pixel column, top pixel row
ocy:    .res 1
ov16:   .res 2
ohit:   .res 1                  ; overlay: a pixel landed in this call

.segment "BSS"
t7:     .res 16                 ; per logical colour: the bit it lights, at each of the 8 pixel positions
t6:     .res 16
t5:     .res 16
t4:     .res 16
t3:     .res 16
t2:     .res 16
t1:     .res 16
t0:     .res 16
ov:     .res 16                 ; overlay pixels, one byte a row

.segment "CODE"

; the character holding the text cells just written (scene cell rc, rr; rc even)
render_text:
        lda rc
        sec
        sbc #4
        lsr a
        sta rcx
        lda rr
        lsr a
        sta rcy
        jmp render_vcell

; render_px_box: redraw the characters over pixel columns rx0..rx1 and pixel rows ry0..ry1 (unless gdefer)
render_px_box:
        lda gdefer
        bne @out
        lda rx1
        cmp #SCN_PX0
        bcc @out
        lda rx0
        cmp #SCN_PX1
        bcs @out
        sec
        sbc #SCN_PX0
        bcs :+
        lda #0
:       lsr a
        lsr a
        lsr a
        sta rx0c
        lda rx1
        cmp #SCN_PX1
        bcc :+
        lda #SCN_PX1-1
:       sec
        sbc #SCN_PX0
        lsr a
        lsr a
        lsr a
        sta rx1c
        lda ry1
        sec
        sbc #8
        bcc @out
        cmp #200
        bcc :+
        lda #199
:       lsr a
        lsr a
        lsr a
        lsr a
        sta ry1c
        lda ry0
        sec
        sbc #8
        bcs :+
        lda #0
:       cmp #200
        bcs @out
        lsr a
        lsr a
        lsr a
        lsr a
        sta ry0c
        sta rcy
@r:     lda rx0c
        sta rcx
@c:     jsr render_vcell
        lda rcx
        inc rcx
        cmp rx1c
        bne @c
        lda rcy
        inc rcy
        cmp ry1c
        bne @r
@out:   rts

; render_all: every character
render_all:
        lda #0
        sta rcy
@r:     lda #0
        sta rcx
@c:     jsr render_vcell
        inc rcx
        lda rcx
        cmp #16
        bne @c
        inc rcy
        lda rcy
        cmp #13
        bne @r
        rts

; cls: scene and characters all background (VDU 12 with background 0), no man or spider
cls:
        lda #0
        sta man_on
        sta spi_on
        ldx #>SCENE
        ldy #$7F
        jsr fill_pages
        ldx #>CHARS
        ldy #(>CHARS) + 12
        jmp fill_pages
; fill pages X..Y with 0
fill_pages:
        stx gp+1
        sty gt
        lda #0
        sta gp
        tay
@p:     sta (gp),y
        iny
        bne @p
        ldx gp+1
        inc gp+1
        cpx gt
        bne @p
        rts

; ---- scene to character ------------------------------------------------------
render_vcell:
        ; the scene: SCENE + cy*1024 + cx*32
        lda rcx
        and #7
        asl a
        asl a
        asl a
        asl a
        asl a
        sta rsrc
        lda rcx
        lsr a
        lsr a
        lsr a
        sta gt
        lda rcy
        asl a
        asl a
        clc
        adc gt
        adc #>SCENE
        sta rsrc+1
        ldy #31
:       lda (rsrc),y
        sta rbuf,y
        dey
        bpl :-
        lda rcy
        cmp #12
        bcc :+
        lda #0                          ; below the status line: nothing
        ldy #31
@z:     sta rbuf+32,y
        dey
        bpl @z
        bmi @marks
:       inc rsrc+1                      ; the next scene row: 512 on
        inc rsrc+1
        ldy #31
:       lda (rsrc),y
        sta rbuf+32,y
        dey
        bpl :-
@marks: lda #0
        .repeat 64, i
        ldx rbuf+i
        ora pm_lo,x
        .endrepeat
        sta rmlo
        lda #0
        .repeat 64, i
        ldx rbuf+i
        ora pm_hi,x
        .endrepeat
        sta rmhi
        ; the overlays
        lda #0
        sta rov
        sta rall
        lda rcx
        asl a
        asl a
        asl a
        adc #SCN_PX0
        sta ocx
        lda rcy
        asl a
        asl a
        asl a
        asl a
        adc #8
        sta ocy
        lda spi_on
        beq :+
        lda spi_px
        sta ox
        lda spi_row
        sta oy
        lda #8
        sta oh
        lda #16
        sta ob
        jsr overlay
        bcc :+
        lda #5                          ; green
        sta rfg
        sta rall
:       lda man_on
        beq :+
        lda man_px
        sta ox
        lda man_row
        sta oy
        lda #16
        sta oh
        lda #0
        sta ob
        jsr overlay
        bcc :+
        lda #1                          ; white
        sta rfg
        sta rall
:       lda rall
        bne @lit
        lda rmlo                        ; nothing but black?
        and #$FE
        ora rmhi
        bne @pick
        ldy #15
        lda #>CHARS
        clc
        adc rcy
        sta rdst+1
        lda rcx
        asl a
        asl a
        asl a
        asl a
        sta rdst
        lda #0
:       sta (rdst),y
        dey
        bpl :-
        rts
@pick:  ; the colour: the first present that is neither the bricks nor blue, then the bricks, then blue
        ldx #15
@p1:    jsr present
        beq @p1n
        lda phys,x
        cmp #6
        beq @p1n
        ldy rcol
        cmp phys,y
        bne @got
@p1n:   dex
        bne @p1
        ldx rcol
        jsr present
        bne :+
        ldx #4
:       lda phys,x
@got:   sta rfg
@lit:   ; t7..t0 for the colours present
        ldx #15
@t:     jsr present
        beq @tn
        lda phys,x
        ldy rall
        beq @same
        cmp #6                          ; an overlay: all but blue
        beq @off
        bne @on
@same:  cmp rfg
        bne @off
@on:    lda #$80
        sta t7,x
        lsr a
        sta t6,x
        lsr a
        sta t5,x
        lsr a
        sta t4,x
        lsr a
        sta t3,x
        lsr a
        sta t2,x
        lsr a
        sta t1,x
        lsr a
        sta t0,x
        bne @tn
@off:   lda #0
        sta t7,x
        sta t6,x
        sta t5,x
        sta t4,x
        sta t3,x
        sta t2,x
        sta t1,x
        sta t0,x
@tn:    dex
        bne @t
        ; the 16 rows
        lda #>CHARS
        clc
        adc rcy
        sta rdst+1
        lda rcx
        asl a
        asl a
        asl a
        asl a
        sta rdst
        .repeat 16, k
        ldx rbuf + (k / 8) * 32 + 2 * (k .mod 8)
        ldy hinib,x
        lda t7,y
        ldy lonib,x
        ora t6,y
        ldx rbuf + (k / 8) * 32 + 2 * (k .mod 8) + 1
        ldy hinib,x
        ora t5,y
        ldy lonib,x
        ora t4,y
        ldx rbuf + (k / 8) * 32 + 16 + 2 * (k .mod 8)
        ldy hinib,x
        ora t3,y
        ldy lonib,x
        ora t2,y
        ldx rbuf + (k / 8) * 32 + 16 + 2 * (k .mod 8) + 1
        ldy hinib,x
        ora t1,y
        ldy lonib,x
        ora t0,y
        ora ov+k
        ldy #k
        sta (rdst),y
        .endrepeat
        lda rcy
        asl a
        asl a
        asl a
        asl a
        ora rcx
        tax
        lda rfg
        sta COLRAM,x
        lda rov                         ; leave ov clear for the next
        beq :+
        lda #0
        ldx #15
@oc:    sta ov,x
        dex
        bpl @oc
:       rts

; present: Z clear if logical colour X is in the cell (X kept)
present:
        cpx #8
        bcs :+
        lda rmlo
        and pbit,x
        rts
:       lda rmhi
        and pbit,x
        rts

; overlay: rows objL/objR[ob..ob+oh-1] at pixel (ox, oy), 16 pixels wide, added to ov for the cell at (ocx, ocy).  Carry set if any pixel lands.
overlay:
        lda ocx                         ; ox < ocx + 8 and ox + 16 > ocx
        clc
        adc #8
        cmp ox
        bcc @no
        beq @no
        lda ox
        clc
        adc #16
        cmp ocx
        bcc @no
        beq @no
        lda oy                          ; oy < ocy + 16 and oy + oh > ocy
        sec
        sbc ocy
        bcc :+
        cmp #16
        bcs @no
:       lda oy
        clc
        adc oh
        bcs :+                          ; (past 255: certainly below ocy)
        cmp ocy
        bcc @no
        beq @no
:       lda ox                          ; the shift: s = ox - ocx + 8, -7..15
        sec
        sbc ocx
        clc
        adc #8
        sta os
        lda #0
        sta ohit
        ldx #0                          ; X = row in the cell
@row:   txa                             ; the overlay's row: ocy + X - oy
        clc
        adc ocy
        sec
        sbc oy
        cmp oh
        bcs @next
        clc
        adc ob
        tay
        lda objL,y
        sta ov16+1
        lda objR,y
        sta ov16
        ldy os
        bmi @left
        beq @put
@sr:    lsr ov16+1
        ror ov16
        dey
        bne @sr
        beq @put
@left:  asl ov16
        iny
        bne @left
@put:   lda ov16
        beq @next
        ora ov,x
        sta ov,x
        lda #1
        sta rov
        sta ohit
@next:  inx
        cpx #16
        bne @row
        lda ohit
        cmp #1
        rts
@no:    clc
        rts

.segment "RODATA"
pbit:   .byte 1, 2, 4, 8, 16, 32, 64, 128, 1, 2, 4, 8, 16, 32, 64, 128
pm_lo:  .repeat 256, i
        .byte ((1 << (i >> 4)) | (1 << (i & 15))) & 255
        .endrepeat
pm_hi:  .repeat 256, i
        .byte ((1 << (i >> 4)) | (1 << (i & 15))) >> 8
        .endrepeat
crow_lo: .repeat 25, i
        .byte <(SCENE + i*512)
        .endrepeat
crow_hi: .repeat 25, i
        .byte >(SCENE + i*512)
        .endrepeat
colofs_lo: .repeat 40, i
        .byte <((i - 4) * 16 * (i >= 4))
        .endrepeat
colofs_hi: .repeat 40, i
        .byte >((i - 4) * 16 * (i >= 4))
        .endrepeat
