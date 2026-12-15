; gfx.s - the BBC MODE 2 screen kept as a "scene" of logical colours, shown on the C64's multicolour bitmap.
;
; MODE 2 is 160 x 256 pixels in 16 logical colours; the C64 bitmap is 160 x 200 in 4x8 cells of up to 4 colours.  The game reads the screen back (POINT)
; to decide where the man may walk and climb, so the port keeps a copy of the screen in logical colours (SCENE, two pixels a byte) and draws the C64 bitmap
; from it.  BBC pixel rows 8-199 (text rows 1-24, the room) are C64 rows 0-191; the status line is BBC text row 25 (pixel rows 200-207), C64 row 24.
; Every shape the game plots lands on 4-pixel columns and 8-row bands, so a plot touches 2 to 6 C64 cells, and those are redrawn from the scene.
; The man and the spider are not in the scene: they are sprites, and probe adds their pixels in, as POINT would see them (EOR 7 and EOR 2).
;
; SCENE layout: cell order like the bitmap.  Cell (c, r) is 16 bytes at SCENE + r*640 + c*16: 8 rows of 2 bytes, each byte two pixels (left one in the high nibble).

SCENE   = $8000                 ; 25 * 40 * 16 = 16000 bytes, to $BE7F
BITMAP  = $6000
SCREEN  = $5C00
COLRAM  = $D800
FONT    = $C000                 ; the C64 character ROM's upper/lower case set, copied at start-up
SPRMAN  = $5800                 ; sprite data blocks (VIC bank 1: pointer $60, $61)
SPRSPI  = $5840

.segment "ZEROPAGE"
gx:     .res 1                  ; pixel column 0-159
gy:     .res 1                  ; BBC pixel row 0-255 (0 = top)
gcol:   .res 1                  ; logical colour for setpix (low nibble), gcolh the same in the high nibble
gcolh:  .res 1
gmode:  .res 1                  ; 0 set (GCOL 0), 1 EOR (GCOL 3)
gfg:    .res 1                  ; plot_glyph: foreground, background (opaque text)
gbg:    .res 1
gopq:   .res 1                  ; plot_glyph: nonzero = opaque (VDU 4 text), else only the set pixels (VDU 5)
gx0:    .res 1
gy0:    .res 1
gptr:   .res 2
gbits:  .res 1
grow:   .res 1
gp:     .res 2
gt:     .res 1
gdefer: .res 1                  ; nonzero: plots leave the bitmap alone (render_all later)
rc:     .res 1                  ; render: cell column, cell row
rr:     .res 1
rsrc:   .res 2
rdst:   .res 2
rs1:    .res 1                  ; the cell's three colours (0 = free)
rs2:    .res 1
rs3:    .res 1
rout:   .res 1
tpair:  .res 4
rx0:    .res 1                  ; render_box bounds (cells)
rx1:    .res 1
ry0:    .res 1
ry1:    .res 1

.segment "BSS"
rbuf:   .res 16
rmark:  .res 16
rc0:    .res 16                 ; per logical colour: its code shifted for pixel 3, 2, 1, 0 of a byte
rc2:    .res 16
rc4:    .res 16
rc6:    .res 16

.segment "RODATA"
hinib:  .repeat 256, i
        .byte i >> 4
        .endrepeat
lonib:  .repeat 256, i
        .byte i & 15
        .endrepeat

.segment "CODE"

; ---- one pixel --------------------------------------------------------------
; gp/Y -> the scene byte holding pixel (gx, gy); carry set if off the scene.
pix_addr:
        lda gy
        sec
        sbc #8
        bcc @off
        cmp #200
        bcs @off
        tax
        and #7
        asl a
        sta gt
        txa
        lsr a
        lsr a
        lsr a
        tax
        lda gx
        cmp #160
        bcs @off
        lsr a
        lsr a
        tay
        lda crow_lo,x
        clc
        adc colofs_lo,y
        sta gp
        lda crow_hi,x
        adc colofs_hi,y
        sta gp+1
        lda gx
        lsr a
        and #1
        ora gt
        tay
        clc
        rts
@off:   sec
        rts

; setpix: pixel (gx, gy) := gcol (gmode 0) or ^= gcol (gmode 1)
setpix:
        jsr pix_addr
        bcs @out
        lda gx
        lsr a
        bcs @lo
        lda gmode
        bne @ehi
        lda (gp),y
        and #$0F
        ora gcolh
        sta (gp),y
@out:   rts
@ehi:   lda (gp),y
        eor gcolh
        sta (gp),y
        rts
@lo:    lda gmode
        bne @elo
        lda (gp),y
        and #$F0
        ora gcol
        sta (gp),y
        rts
@elo:   lda (gp),y
        eor gcol
        sta (gp),y
        rts

; getpix: A = logical colour at (gx, gy) in the scene; 0 off it
getpix:
        lda gy
        cmp #200                ; the status line (BBC text row 25 onwards) reads as background, as the empty rows there did
        bcs @zero
        jsr pix_addr
        bcs @zero
        lda gx
        lsr a
        lda (gp),y
        bcs @lo
        lsr a
        lsr a
        lsr a
        lsr a
        rts
@lo:    and #$0F
        rts
@zero:  lda #0
        rts

; set gcol / gcolh from A
setcol:
        and #$0F
        sta gcol
        asl a
        asl a
        asl a
        asl a
        sta gcolh
        rts

; ---- shapes and characters -----------------------------------------------------
; glyph_ptr: gptr -> the 8 rows of character A (224-246 the game's shapes, 32-127 the font)
glyph_ptr:
        cmp #224
        bcc @font
        sbc #224
        ldx #<shapes
        ldy #>shapes
        bne @mul
@font:  tax
        lda ascii_sc,x
        ldx #<FONT
        ldy #>FONT
@mul:   stx gptr
        sty gptr+1
        ldx #0
        stx gt
        asl a
        rol gt
        asl a
        rol gt
        asl a
        rol gt
        clc
        adc gptr
        sta gptr
        lda gt
        adc gptr+1
        sta gptr+1
        rts

; plot_glyph: the 8 rows at gptr with their top-left pixel at (gx0, gy0); gfg / gbg / gopq / gmode as above.  Redraws the cells it touched.
plot_glyph:
        lda #0
        sta grow
@row:   ldy grow
        lda (gptr),y
        sta gbits
        lda gy0
        clc
        adc grow
        sta gy
        lda gx0
        sta gx
        ldx #8
@bit:   asl gbits
        bcc @clear
        lda gfg
        jsr setcol
        jmp @put
@clear: lda gopq
        beq @next
        lda gbg
        jsr setcol
@put:   txa
        pha
        jsr setpix
        pla
        tax
@next:  inc gx
        dex
        bne @bit
        inc grow
        lda grow
        cmp #8
        bne @row
        ; the cells it touched
        lda gx0
        sta rx0
        clc
        adc #7
        sta rx1
        lda gy0
        sta ry0
        clc
        adc #7
        sta ry1
        jmp render_px_box

; vdu_gfx: character A at pixel (gx0, gy0), set pixels only, colour gfg, gmode as set (VDU 5 with GCOL gmode,gfg)
vdu_gfx:
        jsr glyph_ptr
        lda #0
        sta gopq
        jmp plot_glyph

; vdu_text: character A at text column X (0-19), text row Y (1-25), opaque, gfg on gbg (VDU 4).  Text sits on whole cells, so it is written
; straight into the scene, four pixel pairs a row.
vdu_text:
        stx gx0
        sty gy0
        jsr glyph_ptr
        lda gbg                         ; tpair: the four pixel pairs bg/bg, bg/fg, fg/bg, fg/fg
        and #$0F
        sta gt
        asl a
        asl a
        asl a
        asl a
        sta gbits
        ora gt
        sta tpair
        lda gfg
        and #$0F
        sta grow
        ora gbits
        sta tpair+1
        lda grow
        asl a
        asl a
        asl a
        asl a
        sta grow
        ora gt
        sta tpair+2
        lda gfg
        and #$0F
        ora grow
        sta tpair+3
        ldx gy0                         ; text row Y is scene cell row Y-1, cells 2X and 2X+1
        dex
        bmi @out
        stx rr
        lda gx0
        asl a
        sta rc
        tay
        lda crow_lo,x
        clc
        adc colofs_lo,y
        sta gp
        lda crow_hi,x
        adc colofs_hi,y
        sta gp+1
        ldy #0
@row:   sty gt
        lda (gptr),y
        sta gbits
        tya
        asl a
        tay
        lda gbits
        rol a
        rol a
        rol a
        and #3
        tax
        lda tpair,x
        sta (gp),y
        lda gbits
        lsr a
        lsr a
        lsr a
        lsr a
        and #3
        tax
        lda tpair,x
        iny
        sta (gp),y
        tya
        clc
        adc #15
        tay
        lda gbits
        lsr a
        lsr a
        and #3
        tax
        lda tpair,x
        sta (gp),y
        lda gbits
        and #3
        tax
        lda tpair,x
        iny
        sta (gp),y
        ldy gt
        iny
        cpy #8
        bne @row
        lda gdefer
        bne @out
        jsr render_cell
        inc rc
        jmp render_cell
@out:   rts

; fill_rect: pixels rx0..rx1 x ry0..ry1 (inclusive) := gfg  (rect and text-window clears)
fill_rect:
        lda gfg
        jsr setcol
        lda #0
        sta gmode
        lda ry0
        sta gy
@row:   lda rx0
        sta gx
@px:    jsr setpix
        lda gx
        inc gx
        cmp rx1
        bne @px
        lda gy
        inc gy
        cmp ry1
        bne @row
        ; fall through: redraw the cells

; render_px_box: redraw the cells over pixel columns rx0..rx1 and pixel rows ry0..ry1 (unless gdefer)
render_px_box:
        lda gdefer
        bne @out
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
        lda #0
        .repeat 16, i
        ldy #i
        ora (rsrc),y
        .endrepeat
        bne @full
        ldy #7                          ; empty: all background
@zb:    sta (rdst),y
        dey
        bpl @zb
        rts
@full:  .repeat 16, i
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
        ; colours: screen RAM = rs1 << 4 | rs2, colour RAM = rs3
        ldx rr
        lda scrrow_lo,x
        clc
        adc rc
        sta rdst
        lda scrrow_hi,x
        adc #0
        sta rdst+1
        lda rs1
        asl a
        asl a
        asl a
        asl a
        ora rs2
        ldy #0
        sta (rdst),y
        lda rdst+1
        clc
        adc #>(COLRAM-SCREEN)
        sta rdst+1
        lda rs3
        sta (rdst),y
        rts

; render_all: every cell
render_all:
        lda #0
        sta rr
@r:     lda #0
        sta rc
@c:     jsr render_cell
        inc rc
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
        lda #(SPRMAN & $3FFF) / 64      ; the sprite pointers share the screen RAM's last page
        sta SCREEN+$3F8
        lda #(SPRSPI & $3FFF) / 64
        sta SCREEN+$3F9
        rts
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
