; gfx.s - the BBC MODE 2 screen kept as a "scene" of logical colours, shown on the C64's multicolour bitmap.
;
; MODE 2 is 160 x 256 pixels in 16 logical colours; the C64 bitmap is 160 x 200 in 4x8 cells of up to 4 colours.  The game reads the screen back (POINT)
; to decide where the man may walk and climb, so the port keeps a copy of the screen in logical colours (SCENE, two pixels a byte) and draws the C64 bitmap
; from it.  BBC pixel rows 8-199 (text rows 1-24, the room) are C64 rows 0-191; the status line is BBC text row 25 (pixel rows 200-207), C64 row 24.
; Every shape the game plots lands on 4-pixel columns and 8-row bands, so a plot touches 2 to 6 C64 cells, and those are redrawn from the scene.
; The man and the spider are not in the scene: they are sprites, and probe adds their pixels in, as POINT would see them (EOR 7 and EOR 2).
;
; SCENE layout: cell order like the bitmap.  Cell (c, r) is 16 bytes at SCENE + r*640 + c*16: 8 rows of 2 bytes, each byte two pixels (left one in the high nibble).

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
tpair:  .res 4
rx0:    .res 1                  ; render_box bounds (cells)
rx1:    .res 1
ry0:    .res 1
ry1:    .res 1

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
        cmp #SCN_PX1
        bcs @off
.if SCN_PX0 > 0
        cmp #SCN_PX0
        bcc @off
.endif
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
; A shape on whole cells (gx0 a multiple of 4, its rows one cell row of the room) is written straight into the scene, four pixel pairs a
; row (pfast); any other goes pixel by pixel.  The two give the same scene.
plot_glyph:
        lda gx0
        and #3
        bne @slow
        lda gx0
        cmp #SCN_PX1 - 7
        bcs @slow
.if SCN_PX0 > 0
        cmp #SCN_PX0
        bcc @slow
.endif
        lda gy0
        sec
        sbc #8
        bcc @slow
        cmp #193
        bcs @slow
        tax
        and #7
        bne @slow
        jmp pfast
@slow:  lda #0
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
pdone:  lda gx0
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

; pfast: plot_glyph's shape on whole cells; X = its scene pixel row (a multiple of 8).  tpair: the foreground pair, the background pair (0 if
; transparent), then the pair mask and the value for one pixel pair.
pfast:  txa
        lsr a
        lsr a
        lsr a
        tax
        lda gx0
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
        lda gfg
        jsr setcol
        ora gcol
        sta tpair
        lda gopq
        beq :+
        lda gbg
        jsr setcol
        ora gcol
:       sta tpair+1
        lda #0
        sta grow
@row:   ldy grow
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
        jsr ppair
        iny
        lda gbits
        lsr a
        lsr a
        lsr a
        lsr a
        and #3
        tax
        jsr ppair
        tya
        clc
        adc #15
        tay
        lda gbits
        lsr a
        lsr a
        and #3
        tax
        jsr ppair
        iny
        lda gbits
        and #3
        tax
        jsr ppair
        inc grow
        lda grow
        cmp #8
        bne @row
        lda #0                          ; as the pixel by pixel way leaves them
        sta gbits
        lda gx0
        clc
        adc #8
        sta gx
        lda gy0
        clc
        adc #7
        sta gy
        jmp pdone
; ppair: scene byte (gp),Y gets pixel pair X of the shape (X: bit 1 the left pixel set, bit 0 the right)
ppair:  lda pmask,x
        sta tpair+2
        and tpair
        sta tpair+3                     ; the set pixels in the foreground
        lda gopq
        beq @tr
        lda tpair+2                     ; opaque: the clear ones in the background, and the whole byte written
        eor #$FF
        and tpair+1
        ora tpair+3
        sta tpair+3
        lda #$FF
        sta tpair+2
@tr:    lda gmode
        beq @set
        lda (gp),y
        eor tpair+3
        sta (gp),y
        rts
@set:   lda tpair+2
        eor #$FF
        and (gp),y
        ora tpair+3
        sta (gp),y
        rts
pmask:  .byte $00, $0F, $F0, $FF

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
        TEXT_COLUMN                     ; (a platform's narrower screen moves or drops columns: gx0; carry set = dropped)
        bcs @out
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
        jmp render_text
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
        jmp render_px_box               ; redraw the cells

.include "render_c64.s"
