; render_c64.s - the scene shown on the C64's multicolour bitmap (gfx.s has the scene itself)

.segment "ZEROPAGE"
rs1:    .res 1                  ; the cell's three colours (0 = free)
rs2:    .res 1
rs3:    .res 1
rout:   .res 1
rh:     .res 1                  ; the cell's cache place
rmk:    .res 2                  ; a row of rdirty

.segment "BSS"
rbuf:   .res 16
rmark:  .res 16
rc0:    .res 16                 ; per logical colour: its code shifted for pixel 3, 2, 1, 0 of a byte
rc2:    .res 16
rc4:    .res 16
rc6:    .res 16
; a cache of drawn cells, 256 places chosen by the sum of a cell's 16 scene bytes (a room has a few dozen different cells): byte i of
; every place's scene bytes in cscene+i*256, then its bitmap bytes and its screen RAM and colour RAM bytes the same way
cscene: .res 16*256
cbits:  .res 8*256
ccol1:  .res 256
ccol2:  .res 256
rdirty: .res 1000               ; per cell: written to since cls (render_all draws only these; the rest are still clear)

.segment "CODE"

; the two cells of a text character just written (drawn now, or marked for render_all)
render_text:
        lda gdefer
        bne @mark
        jsr render_cell
        inc rc
        jmp render_cell
@mark:  ldx rr
        lda mrow_lo,x
        sta rmk
        lda mrow_hi,x
        sta rmk+1
        ldy rc
        lda #1
        sta (rmk),y
        iny
        sta (rmk),y
        rts

; render_px_box: redraw the cells over pixel columns rx0..rx1 and pixel rows ry0..ry1 (with gdefer: mark them for render_all)
render_px_box:
        lda rx1
        cmp #160
        bcc :+
        lda #159
:       lsr a
        lsr a
        sta rx1
        lda rx0
        lsr a
        lsr a
        sta rx0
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
        sta ry1
        lda ry0
        sec
        sbc #8
        bcs :+
        lda #0
:       lsr a
        lsr a
        lsr a
        sta ry0
        sta rr
        lda gdefer
        bne @m
@r:     lda rx0
        sta rc
@c:     jsr render_cell
        lda rc
        inc rc
        cmp rx1
        bne @c
        lda rr
        inc rr
        cmp ry1
        bne @r
@out:   rts
@m:     ldx rr
        lda mrow_lo,x
        sta rmk
        lda mrow_hi,x
        sta rmk+1
        lda #1
        ldy rx0
:       sta (rmk),y
        cpy rx1
        iny
        bcc :-
        lda rr
        inc rr
        cmp ry1
        bne @m
        rts

; ---- scene to bitmap ---------------------------------------------------------
; render_cell: draw cell (rc, rr) from the scene.  The cell's 16 bytes are copied to rbuf; pass 1 marks the logical colours present, pass 2
; gives each its 2-bit code (colours in the order met: screen RAM high nibble, low nibble, colour RAM; a fourth one shares the third's), pass 3
; packs the codes four pixels a byte with tables already shifted into place.
render_cell:
        ldx rr
        ldy rc
        lda crow_lo,x
        clc
        adc colofs_lo,y
        sta rsrc
        lda crow_hi,x
        adc colofs_hi,y
        sta rsrc+1
        lda bmrow_lo,x
        clc
        adc colx8_lo,y
        sta rdst
        lda bmrow_hi,x
        adc colx8_hi,y
        sta rdst+1
        clc                             ; the cell's cache place: the sum of its bytes
        lda #0
        .repeat 16, i
        ldy #i
        adc (rsrc),y
        .endrepeat
        sta rh
        tax
        bne @full
        .repeat 16, i                   ; a sum of 0: empty, or not
        ldy #i
        ora (rsrc),y
        .endrepeat
        bne @full
        ldy #7                          ; empty: all background
@zb:    sta (rdst),y
        dey
        bpl @zb
        rts
@full:  .repeat 16, i                   ; the same as the cell kept in its place: copy what that gave
        ldy #i
        lda (rsrc),y
        cmp cscene+i*256,x
        beq :+
        jmp @new
:
        .endrepeat
        .repeat 8, r
        lda cbits+r*256,x
        ldy #r
        sta (rdst),y
        .endrepeat
        lda ccol2,x
        pha
        lda ccol1,x
        jmp @colour
@new:   .repeat 16, i
        ldy #i
        lda (rsrc),y
        sta rbuf+i
        .endrepeat
        lda #0
        .repeat 16, i
        sta rmark+i
        .endrepeat
        lda #1
        .repeat 16, i
        ldx rbuf+i
        ldy hinib,x
        sta rmark,y
        ldy lonib,x
        sta rmark,y
        .endrepeat
        lda #0
        sta rs1
        sta rs2
        sta rs3
        sta rc0                         ; code 0 for logical 0 (background)
        sta rc2
        sta rc4
        sta rc6
        ldx #15
@as:    lda rmark,x
        beq @an
        lda phys,x
        cmp rs1
        beq @a1
        cmp rs2
        beq @a2
        cmp rs3
        beq @a3
        ldy rs1
        bne :+
        sta rs1
        beq @a1
:       ldy rs2
        bne :+
        sta rs2
        beq @a2
:       ldy rs3
        bne @a3
        sta rs3
@a3:    lda #3
        bne @set
@a2:    lda #2
        bne @set
@a1:    lda #1
@set:   sta rc0,x
        asl a
        asl a
        sta rc2,x
        asl a
        asl a
        sta rc4,x
        asl a
        asl a
        sta rc6,x
@an:    dex
        bne @as
        .repeat 8, r
        ldx rbuf+2*r
        ldy hinib,x
        lda rc6,y
        ldy lonib,x
        ora rc4,y
        ldx rbuf+2*r+1
        ldy hinib,x
        ora rc2,y
        ldy lonib,x
        ora rc0,y
        ldy #r
        sta (rdst),y
        .endrepeat
        ; colours: screen RAM = rs1 << 4 | rs2, colour RAM = rs3; and all of it kept for the next cell like this one
        ldx rh
        .repeat 16, i
        lda rbuf+i
        sta cscene+i*256,x
        .endrepeat
        .repeat 8, r
        ldy #r
        lda (rdst),y
        sta cbits+r*256,x
        .endrepeat
        lda rs3
        sta ccol2,x
        pha
        lda rs1
        asl a
        asl a
        asl a
        asl a
        ora rs2
        sta ccol1,x
@colour:
        pha
        ldx rr
        lda scrrow_lo,x
        clc
        adc rc
        sta rdst
        lda scrrow_hi,x
        adc #0
        sta rdst+1
        pla
        ldy #0
        sta (rdst),y
        lda rdst+1
        clc
        adc #>(COLRAM-SCREEN)
        sta rdst+1
        pla
        sta (rdst),y
        rts
; render_all: every cell written to since cls (cls left the rest clear)
render_all:
        lda #0
        sta rr
@r:     ldx rr
        lda mrow_lo,x
        sta rmk
        lda mrow_hi,x
        sta rmk+1
        lda #0
        sta rc
@c:     ldy rc
        lda (rmk),y
        beq :+
        jsr render_cell
:       inc rc
        lda rc
        cmp #40
        bne @c
        inc rr
        lda rr
        cmp #25
        bne @r
        rts

; cls: scene and bitmap all background (VDU 12 with background 0), sprites off
cls:
        lda #0
        sta $D015
        sta man_on
        sta spi_on
        ldx #>SCENE
        ldy #(>SCENE) + 63              ; $8000-$BEFF
        jsr fill_pages
        ldx #>BITMAP
        ldy #(>BITMAP) + 31
        jsr fill_pages
        ldx #>SCREEN
        ldy #(>SCREEN) + 3
        jsr fill_pages
        ldx #250                        ; no cell written yet
:       sta rdirty-1,x
        sta rdirty+249,x
        sta rdirty+499,x
        sta rdirty+749,x
        dex
        bne :-
        lda #(SPRMAN & $3FFF) / 64      ; the sprite pointers share the screen RAM's last page
        sta SCREEN+$3F8
        lda #(SPRSPI & $3FFF) / 64
        sta SCREEN+$3F9
        rts
; fill pages X..Y with 0, four pages a pass (the number of pages is a multiple of 4)
fill_pages:
        iny
        sty gt
        lda #0
@blk:   stx @a+2
        inx
        stx @b+2
        inx
        stx @c+2
        inx
        stx @d+2
        inx
        tay
@a:     sta $FF00,y
@b:     sta $FF00,y
@c:     sta $FF00,y
@d:     sta $FF00,y
        iny
        bne @a
        cpx gt
        bne @blk
        rts

.segment "RODATA"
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
mrow_lo: .repeat 25, i
        .byte <(rdirty + i*40)
        .endrepeat
mrow_hi: .repeat 25, i
        .byte >(rdirty + i*40)
        .endrepeat
scrrow_lo: .repeat 25, i
        .byte <(SCREEN + i*40)
        .endrepeat
scrrow_hi: .repeat 25, i
        .byte >(SCREEN + i*40)
        .endrepeat
